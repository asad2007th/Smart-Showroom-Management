# Page loading

| Coverage | Expected | Actual | Status |
| --- | --- | --- | --- |
| Flask staff page API | All 11 slugs checked for each of five roles | 31 allowed combinations returned 200 with a title. 24 denied combinations returned 403. | PASS |
| Desktop Edge | Open every allowed menu, verify title, refresh and sign out | 31 pages rendered and refreshed. No console errors or failed asset requests in the final run. | PASS |
| Public request in Edge | Open from staff sign-in at 390 px, submit a test booking request and verify receipt | The browser showed the generated ID, and SQL confirmed a New inquiry. | PASS |
| Early timed-out queries | Staff lead list, dropdowns and Sales dashboard | HTTP 503 in preliminary runs. Revised queries passed the final browser run. | FIXED |
| Additional UI states | All possible buttons, empty datasets and mobile staff layouts | No exhaustive browser exercise | NOT TESTED |

[Role matrix](role_test_matrix.md) ? [Flask page evidence](app-verification.json) ? [Edge evidence](browser-verification.json)
