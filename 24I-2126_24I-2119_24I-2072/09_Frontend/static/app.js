"use strict";

const login = document.querySelector("#login");
const loginForm = document.querySelector("#login-form");
const loginError = document.querySelector("#login-error");
const workspace = document.querySelector("#workspace");
const main = document.querySelector("#main-content");
const page = document.querySelector("#page");
const navigation = document.querySelector("#navigation");
const menuToggle = document.querySelector("#menu-toggle");
const backdrop = document.querySelector("#sidebar-backdrop");
const numberFormat = new Intl.NumberFormat("en-PK", { maximumFractionDigits: 2 });
const statusClass = {
  approved: "good", available: "good", paid: "good", delivered: "good",
  completed: "good", executed: "good", sold: "good", received: "good",
  pending: "attention", reserved: "attention", assigned: "attention",
  busy: "attention", negotiation: "attention", scheduled: "attention",
  hot: "attention", "low stock": "attention", "in progress": "attention",
  rejected: "bad", urgent: "bad", overdue: "bad", cancelled: "bad", lost: "bad",
  "out of stock": "bad"
};
const state = {
  user: null,
  csrf: "",
  pages: [],
  page: "",
  filters: new Map(),
  revision: 0,
  pending: false,
  submitting: false
};

function node(tag, className, content) {
  const element = document.createElement(tag);
  if (className) element.className = className;
  if (content != null) element.textContent = content;
  return element;
}

function display(value) {
  if (value == null || value === "") return "—";
  if (typeof value === "number") return numberFormat.format(value);
  if (typeof value === "boolean") return value ? "Yes" : "No";
  return String(value);
}

async function request(url, body) {
  const headers = { Accept: "application/json" };
  const config = { headers };
  if (body !== undefined) {
    config.method = "POST";
    config.body = JSON.stringify(body);
    headers["Content-Type"] = "application/json";
    if (state.csrf) headers["X-CSRF-Token"] = state.csrf;
  }
  let response;
  try {
    response = await fetch(url, config);
  } catch {
    throw new Error("Could not connect to the showroom app. Check that it is running and try again.");
  }
  const payload = await response.json().catch(() => ({}));
  if (!response.ok) {
    const message = payload.error || "This request could not be completed. Please try again.";
    const error = new Error(typeof message === "string" ? message : "Please check your entries and try again.");
    error.status = response.status;
    throw error;
  }
  return payload;
}

function notify(message, isError = false) {
  const toast = node("div", "toast" + (isError ? " error" : ""));
  const close = node("button", "", "×");
  close.type = "button";
  close.setAttribute("aria-label", "Dismiss notification");
  close.addEventListener("click", () => toast.remove());
  toast.append(node("span", "", message), close);
  document.querySelector("#toasts").append(toast);
  window.setTimeout(() => toast.remove(), isError ? 8000 : 4800);
}

function sidebar(open, focus = false) {
  workspace.classList.toggle("menu-open", open);
  menuToggle.setAttribute("aria-expanded", String(open));
  menuToggle.setAttribute("aria-label", open ? "Close navigation" : "Open navigation");
  backdrop.hidden = !open;
  if (focus) {
    if (open) (navigation.querySelector('[aria-current="page"]') || navigation.querySelector("a"))?.focus();
    else menuToggle.focus();
  }
}

function department(role) {
  const name = String(role || "").toLowerCase();
  return ["sales", "finance", "workshop", "inventory"].find((term) => name.includes(term)) || "admin";
}

function pageIcon(id, label) {
  const name = (id + " " + label).toLowerCase();
  if (/dashboard|overview|home/.test(name)) return "▦";
  if (/mis|analytics|report/.test(name)) return "▥";
  if (/inventory|stock|part/.test(name)) return "▣";
  if (/finance|payment|expense|invoice/.test(name)) return "₨";
  if (/approval/.test(name)) return "✓";
  if (/workshop|service/.test(name)) return "⚒";
  if (/booking|drive/.test(name)) return "◷";
  if (/audit|history|log/.test(name)) return "☷";
  if (/inquir|lead|sales/.test(name)) return "◈";
  return "▪";
}

function refreshNavigation() {
  navigation.replaceChildren();
  for (const entry of state.pages) {
    const link = node("a", "nav-item");
    link.href = "#" + encodeURIComponent(entry.id);
    link.dataset.page = entry.id;
    const icon = node("span", "nav-icon", pageIcon(entry.id, entry.label));
    icon.setAttribute("aria-hidden", "true");
    link.append(icon, node("span", "", entry.label));
    link.addEventListener("click", (event) => {
      if (event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return;
      event.preventDefault();
      navigate(entry.id, true);
    });
    navigation.append(link);
  }
}

function setSession(payload) {
  state.user = payload.user || null;
  state.csrf = payload.csrf || "";
  state.pages = Array.isArray(payload.pages) ? payload.pages : [];
  login.hidden = Boolean(state.user);
  workspace.hidden = !state.user;
  document.querySelector("#skip-link").hidden = !state.user;
  sidebar(false);
  if (!state.user) {
    state.revision += 1;
    state.pending = false;
    state.page = "";
    state.filters.clear();
    page.replaceChildren();
    navigation.replaceChildren();
    return;
  }
  const { name, role, branch } = state.user;
  workspace.dataset.department = department(role);
  document.querySelector("#account-name").textContent = name || "Staff";
  document.querySelector("#account-role").textContent = role || "";
  document.querySelector("#branch-name").textContent = branch || "";
  document.querySelector("#avatar").textContent = (name || "Staff").split(/\s+/).filter(Boolean).slice(0, 2).map((part) => part[0]).join("").toUpperCase();
  refreshNavigation();
  navigate(hashPage(), false);
}

function hashPage() {
  try {
    return decodeURIComponent(window.location.hash.slice(1));
  } catch {
    return "";
  }
}

function navigate(id, focus) {
  if (!state.user) return;
  const entry = state.pages.find((item) => item.id === id) || state.pages[0];
  if (!entry) {
    pageError("Your account has no assigned pages.");
    return;
  }
  if (hashPage() !== entry.id) {
    const url = "#" + encodeURIComponent(entry.id);
    if (focus && entry.id === id) history.pushState(null, "", url);
    else history.replaceState(null, "", url);
  }
  state.page = entry.id;
  sidebar(false);
  document.querySelector("#breadcrumb-page").textContent = entry.label;
  for (const link of navigation.querySelectorAll("a")) {
    if (link.dataset.page === entry.id) link.setAttribute("aria-current", "page");
    else link.removeAttribute("aria-current");
  }
  if (focus) {
    window.scrollTo(0, 0);
    main.focus({ preventScroll: true });
  }
  loadPage();
}

function filtersFor(id = state.page) {
  return state.filters.get(id) || {};
}

function setFilters(values, id = state.page) {
  state.filters.set(id, Object.fromEntries(Object.entries(values).filter(([, value]) => value != null && value !== "")));
}

function pageLoading() {
  const box = node("div", "panel loading-card");
  box.setAttribute("aria-label", "Loading workspace");
  const bars = node("div", "skeleton");
  bars.setAttribute("aria-hidden", "true");
  for (let index = 0; index < 3; index += 1) bars.append(node("div"));
  box.append(bars);
  page.replaceChildren(box);
}

function pageError(message) {
  const box = node("div", "panel page-error");
  const retry = node("button", "button", "Try again");
  retry.type = "button";
  retry.addEventListener("click", () => loadPage());
  box.append(node("h1", "section-title", "Could not load this page"), node("p", "", message));
  if (state.page) box.append(retry);
  page.replaceChildren(box);
}

async function loadPage({ quiet = false } = {}) {
  const id = state.page;
  if (!id || (quiet && (state.pending || state.submitting))) return;
  const revision = ++state.revision;
  const query = new URLSearchParams(filtersFor(id)).toString();
  state.pending = true;
  if (!quiet) {
    page.setAttribute("aria-busy", "true");
    pageLoading();
  }
  try {
    const payload = await request("/api/page/" + encodeURIComponent(id) + (query ? "?" + query : ""));
    if (revision !== state.revision) return;
    if (quiet) refreshLiveContent(payload);
    else renderPage(payload);
  } catch (error) {
    if (revision !== state.revision) return;
    if (error.status === 401) {
      await restoreSession();
      notify("Please sign in to continue.", true);
    } else if (quiet) {
      const indicator = page.querySelector(".live-status");
      if (indicator) {
        indicator.classList.add("stale");
        indicator.textContent = "Stock refresh paused";
      }
    } else {
      pageError(error.message);
    }
  } finally {
    if (revision === state.revision) {
      state.pending = false;
      page.removeAttribute("aria-busy");
    }
  }
}

function heading(data) {
  const dashboard = /dashboard|overview|home/i.test(state.page);
  const section = node("header", "page-heading" + (dashboard ? " hero" : ""));
  const text = node("div");
  if (dashboard) text.append(node("p", "eyebrow", state.user.role || "Showroom operations"));
  text.append(node("h1", "", data.title || "Workspace"));
  if (data.description) text.append(node("p", "", data.description));
  section.append(text);
  if (data.forms?.length || isLivePage()) {
    const controls = node("div", "page-heading-actions");
    if (isLivePage()) controls.append(node("span", "live-status", liveLabel()));
    if (data.forms?.length) {
      const jump = node("button", "button primary", data.forms.length === 1 ? data.forms[0].title : "Actions");
      jump.type = "button";
      jump.addEventListener("click", () => {
        const actionPanel = page.querySelector(".action-panel");
        if (!actionPanel) return;
        const first = actionPanel.querySelector("details");
        first.open = true;
        const summary = first.querySelector("summary");
        summary.focus({ preventScroll: true });
        actionPanel.scrollIntoView({ block: "start", behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
      });
      controls.append(jump);
    }
    section.append(controls);
  }
  return section;
}

function inputField(field, value, forFilter = false) {
  const label = node("label", "field");
  const caption = node("span", "", field.label || field.name);
  let control;
  const filterType = field.name === "q" ? "search" : ["from", "to"].includes(field.name) ? "date" : "text";
  const type = field.type || (field.options?.length ? "select" : forFilter ? filterType : "text");
  if (type === "select") {
    control = node("select");
    const blank = node("option", "", field.placeholder || (forFilter ? "All" : "Choose an option"));
    blank.value = "";
    control.append(blank);
    for (const choice of field.options || []) {
      const option = node("option", "", choice.label ?? choice.value ?? choice);
      option.value = choice.value ?? choice;
      control.append(option);
    }
  } else if (type === "textarea") {
    control = node("textarea");
  } else {
    control = node("input");
    const allowed = ["text", "search", "number", "date", "time", "datetime-local", "checkbox", "tel", "email", "password"];
    control.type = allowed.includes(type) ? type : "text";
  }
  control.name = field.name;
  control.setAttribute("aria-label", caption.textContent);
  control.required = Boolean(field.required);
  if (field.placeholder && type !== "select") control.placeholder = field.placeholder;
  if (type === "checkbox") {
    label.classList.add("checkbox-field");
    control.checked = value === true || value === "true" || value === 1;
  } else {
    control.value = value ?? "";
  }
  if (type === "number") {
    control.step = field.step ?? "any";
    if (field.min != null) control.min = field.min;
    if (field.max != null) control.max = field.max;
  }
  if (field.maxlength && ["text", "textarea", "search", "tel", "email", "password"].includes(type)) {
    control.maxLength = field.maxlength;
  }
  label.append(caption, control);
  if (field.help && type !== "checkbox") label.append(node("small", "", field.help));
  return label;
}

function filterBar(definitions) {
  const current = filtersFor();
  const form = node("form", "filters");
  form.setAttribute("aria-label", "Filter records");
  for (const definition of definitions) form.append(inputField(definition, current[definition.name], true));
  const actions = node("div", "filter-actions");
  const apply = node("button", "button primary", "Apply filters");
  const clear = node("button", "button", "Reset");
  apply.type = "submit";
  clear.type = "button";
  clear.addEventListener("click", () => {
    setFilters({});
    loadPage();
  });
  actions.append(apply, clear);
  form.append(actions);
  form.addEventListener("submit", (event) => {
    event.preventDefault();
    setFilters({ ...current, ...Object.fromEntries(new FormData(form)) });
    loadPage();
  });
  return form;
}

function metricCards(metrics) {
  const group = node("section", "metric-grid");
  group.setAttribute("aria-label", "Key metrics");
  const icons = ["◈", "▣", "◷", "▥"];
  metrics.forEach((metric, index) => {
    const card = node("article", "metric");
    const header = node("div", "metric-header");
    const icon = node("span", "metric-icon", icons[index % icons.length]);
    icon.setAttribute("aria-hidden", "true");
    header.append(node("span", "", metric.label), icon);
    const value = display(metric.value);
    card.append(header, node("p", value.length > 10 ? "metric-value is-long" : "metric-value", value));
    if (metric.detail) card.append(node("p", "metric-detail", metric.detail));
    group.append(card);
  });
  return group;
}

function valueLabel(chart, raw) {
  if (raw == null || raw === "") return "—";
  const val = display(Number(raw));
  if (chart.currency) return chart.currency + " " + val;
  if (chart.unit === "%") return val + "%";
  return chart.unit ? val + " " + chart.unit : val;
}

function chartCards(charts) {
  const group = node("section", "chart-grid");
  group.setAttribute("aria-label", "Charts");
  for (const chart of charts) {
    const card = node("article", "panel chart-card");
    card.append(node("h2", "section-title", chart.title));
    const list = node("ul", "chart-list");
    const values = (chart.values || []).map((value) => Number(value) || 0);
    const scale = Math.max(1, ...values.map(Math.abs));
    (chart.labels || []).forEach((label, index) => {
      const row = node("li", "chart-row");
      const track = node("div", "chart-track");
      track.setAttribute("aria-hidden", "true");
      const value = values[index] || 0;
      const bar = node("div", "chart-fill" + (value < 0 ? " negative" : ""));
      bar.style.setProperty("--bar-width", ((Math.abs(value) / scale) * 100) + "%");
      track.append(bar);
      row.append(node("span", "chart-key", label), track, node("span", "chart-value", valueLabel(chart, chart.values?.[index])));
      list.append(row);
    });
    card.append(list.childElementCount ? list : node("p", "empty", "No data for this chart."));
    group.append(card);
  }
  return group;
}

function drillButton(drill, row, text) {
  const button = node("button", "drill", text || drill.label || "View details");
  button.type = "button";
  if (drill.label) button.title = drill.label;
  button.addEventListener("click", () => {
    const target = drill.page || state.page;
    const value = row[drill.valueField || drill.field];
    if (value == null || value === "") return;
    setFilters({ ...filtersFor(target), [drill.param || drill.field]: value }, target);
    if (target === state.page) loadPage();
    else navigate(target, true);
  });
  return button;
}

function tableStack(tables) {
  const stack = node("div", "table-stack");
  for (const data of tables) {
    const card = node("section", "panel");
    const header = node("div", "panel-title");
    const rows = data.rows || [];
    const columns = data.columns || [];
    const title = node("h2", "section-title", data.title);
    header.append(title, node("span", "table-count", numberFormat.format(rows.length) + (rows.length === 1 ? " record shown" : " records shown")));
    card.append(header);
    if (!rows.length || !columns.length) {
      card.append(node("p", "empty", data.empty || "No records match this view."));
      stack.append(card);
      continue;
    }
    const drill = data.drill;
    const extraDrill = drill?.field && !columns.some((column) => column.key === drill.field);
    const wrap = node("div", "table-wrap");
    wrap.tabIndex = 0;
    const table = node("table");
    table.setAttribute("aria-label", data.title || "Records");
    const head = table.createTHead().insertRow();
    for (const column of columns) {
      const cell = node("th", "", column.label || column.key);
      cell.scope = "col";
      head.append(cell);
    }
    if (extraDrill) {
      const cell = node("th", "", drill.label || "Details");
      cell.scope = "col";
      head.append(cell);
    }
    const body = table.createTBody();
    for (const row of rows) {
      const tr = body.insertRow();
      for (const column of columns) {
        const td = tr.insertCell();
        const value = row[column.key];
        const text = display(value);
        if (drill?.field === column.key && value != null && value !== "") {
          td.append(drillButton(drill, row, text));
        } else if (value && /status|priority|state/i.test(column.key)) {
          const badgeClass = statusClass[String(value).toLowerCase()] || "";
          td.append(node("span", "status " + badgeClass, text));
        } else {
          td.textContent = text;
        }
      }
      if (extraDrill) {
        const td = tr.insertCell();
        if (row[drill.valueField || drill.field] != null) td.append(drillButton(drill, row));
      }
    }
    wrap.append(table);
    card.append(wrap);
    stack.append(card);
  }
  return stack;
}

function actionForm(definition) {
  const details = node("details");
  details.append(node("summary", "", definition.title));
  const form = node("form", "action-form");
  for (const field of definition.fields || []) form.append(inputField(field, field.default ?? field.value));
  const errorBox = node("p", "inline-error");
  errorBox.hidden = true;
  errorBox.setAttribute("role", "alert");
  const submitBox = node("div", "form-submit");
  const submit = node("button", "button primary", definition.submit || "Save");
  submit.type = "submit";
  submitBox.append(submit);
  form.append(errorBox, submitBox);
  details.append(form);
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    if (state.submitting) return;
    const id = state.page;
    const values = Object.fromEntries(new FormData(form));
    for (const input of form.querySelectorAll('input[type="checkbox"]')) values[input.name] = input.checked;
    submit.disabled = true;
    state.submitting = true;
    errorBox.hidden = true;
    try {
      const result = await request("/api/action/" + encodeURIComponent(definition.id), values);
      notify(result.message || "Changes saved.");
      if (state.page === id) await loadPage();
    } catch (error) {
      if (error.status === 401) {
        await restoreSession();
        notify("Please sign in to continue.", true);
      } else {
        errorBox.textContent = error.message;
        errorBox.hidden = false;
      }
    } finally {
      state.submitting = false;
      submit.disabled = false;
    }
  });
  return details;
}

function actionPanel(forms) {
  const panel = node("section", "panel action-panel");
  const head = node("div", "panel-title");
  head.append(node("h2", "section-title", "Actions"));
  const stack = node("div", "form-stack");
  for (const definition of forms) stack.append(actionForm(definition));
  panel.append(head, stack);
  return panel;
}

function pageData(data) {
  const wrapper = node("div", "page-data");
  if (data.metrics?.length) wrapper.append(metricCards(data.metrics));
  if (data.charts?.length) wrapper.append(chartCards(data.charts));
  if (data.tables?.length) wrapper.append(tableStack(data.tables));
  if (!wrapper.childElementCount && !data.forms?.length) wrapper.append(node("p", "panel empty", "No records to display."));
  return wrapper;
}

function renderPage(data) {
  const content = [heading(data)];
  if (data.filters?.length) content.push(filterBar(data.filters));
  if (data.forms?.length) content.push(actionPanel(data.forms));
  content.push(pageData(data));
  page.replaceChildren(...content);
}

function isLivePage() {
  return Boolean(liveLabel());
}

function liveLabel() {
  return { inventory: "Live stock", leads: "Live leads", workshop: "Live jobs" }[state.page];
}

function refreshLiveContent(payload) {
  const current = page.querySelector(".page-data");
  if (current && !current.contains(document.activeElement)) current.replaceWith(pageData(payload));
  const indicator = page.querySelector(".live-status");
  if (indicator) {
    indicator.classList.remove("stale");
    indicator.textContent = liveLabel();
  }
}

async function restoreSession() {
  const loginSubmit = loginForm.querySelector('button[type="submit"]');
  loginSubmit.disabled = true;
  try {
    const payload = await request("/api/session");
    setSession(payload);
  } catch (error) {
    setSession({});
    loginError.textContent = error.message;
    loginError.hidden = false;
  } finally {
    loginSubmit.disabled = false;
  }
}

loginForm.querySelector(".password-toggle").addEventListener("click", (event) => {
  const button = event.currentTarget;
  const control = loginForm.elements.password;
  const hidden = control.type === "password";
  control.type = hidden ? "text" : "password";
  button.textContent = hidden ? "Hide" : "Show";
  button.setAttribute("aria-pressed", String(hidden));
});

loginForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  const button = loginForm.querySelector('button[type="submit"]');
  button.textContent = "Signing in…";
  button.disabled = true;
  loginError.hidden = true;
  try {
    const payload = await request("/api/login", Object.fromEntries(new FormData(loginForm)));
    setSession(payload);
    loginForm.reset();
    loginForm.elements.password.type = "password";
    const toggle = loginForm.querySelector(".password-toggle");
    toggle.textContent = "Show";
    toggle.setAttribute("aria-pressed", "false");
    if (state.user) main.focus({ preventScroll: true });
  } catch (error) {
    loginError.textContent = error.message;
    loginError.hidden = false;
  } finally {
    button.textContent = "Sign in";
    button.disabled = false;
  }
});

document.querySelector("#logout").addEventListener("click", async () => {
  try {
    const payload = await request("/api/logout", {});
    setSession({ csrf: payload.csrf });
    if (!state.csrf) await restoreSession();
    loginForm.elements.username.focus();
  } catch (error) {
    notify(error.message, true);
  }
});
menuToggle.addEventListener("click", () => sidebar(!workspace.classList.contains("menu-open"), true));
backdrop.addEventListener("click", () => sidebar(false, true));
window.addEventListener("keydown", (event) => {
  if (event.key === "Escape" && workspace.classList.contains("menu-open")) sidebar(false, true);
});
window.addEventListener("hashchange", () => {
  if (hashPage() !== "main-content") navigate(hashPage(), true);
});
window.setInterval(() => {
  if (state.user && isLivePage() && !document.hidden) loadPage({ quiet: true });
}, 10000);

const today = document.querySelector("#today");
const localDate = new Date();
today.textContent = new Intl.DateTimeFormat("en-PK", { dateStyle: "medium" }).format(localDate);
today.dateTime = localDate.toISOString();
if (document.documentElement.dataset.showroomMode === "live") restoreSession();
