# Security verification

| ID | Test | Expected and actual | Database verification | Status |
| --- | --- | --- | --- | --- |
| S01 | Guest access and role-denied page and action requests | 401 for guests and 403 for forbidden actions and pages | Live role/session lookup. No denied-action mutation snapshots. | PASS for HTTP behavior |
| S02 | Missing/invalid CSRF including non-ASCII token | 403 | No write verification | PASS |
| S03 | Incorrect password and malformed JSON data | Invalid credentials return 401. Invalid types return 400. | Live account lookup for incorrect password | PASS |
| S04 | Logout and deactivated/expired identity behavior | Logout ends access. Simulated missing identity returned 401. | Logout tested live. Missing account simulated. | PASS within scope |
| S05 | Contact detail masking and Sales database grants | Masked contact data. Base purchase cost, margin and payment procedure denied to Sales. | Live | PASS |
| S06 | Database errors | Mocked connection failure returns a generic error. | Mocked failure | PASS |
| S07 | Branch-level authorization | Existing branch filters are query filters. There is no general branch isolation policy. | Cross-branch policy and object-level access require specification and verification. | NOT IMPLEMENTED |
| S08 | Injection and XSS | SQL values are generally parameterized and client uses textContent for displayed data. | Static review | NOT TESTED dynamically |
| S09 | Financial and audit deletion | No delete UI or registered actions for these records. | SQL permission metadata confirms the five database personas lack DELETE grants on four protected tables. | PASS for permission metadata |
