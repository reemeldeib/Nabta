# Nabta — Arabic/English interface completion report

Date: 11 December 2026. The shared interface supports English and Egyptian Arabic for the login screen and all four personas. It retains the green/gold branding and existing backend workflow. No schema, backend function, RLS policy, seed or Auth account was changed. No hosted business-data tests, deployment, commit or push were performed.

## Coverage

The centralized dictionary in [i18n.js](../frontend/i18n.js) contains **489 phrase translations and 114 known-code mappings**. English source phrases are the dictionary keys. Shared render helpers handle navigation, headings, workload cards, forms, field labels, controls, status badges, error/loading/empty states, confirmations, operational instructions, reports and CSV column headings. There are no duplicated Arabic pages or new frameworks.

| Persona | Tabs covered in both languages |
| --- | --- |
| Owner | Home, Farm, Budget, Payback, Report |
| Manager | Home, Crops, Map, Review, Report |
| Operator | Scan, Map, Plan, Run, Report |
| Executor | Today, Tank, Help |

The login screen includes translated loading, invalid credentials, validation, password visibility, session restoration and access-error messages. A compact language button sits **inside the phone's page header, immediately beside the circular profile icon** on every dashboard tab, with matching placement on login and access screens. It follows the original Executor button styling and mirrors in RTL. English displays **عربي**; Arabic displays **EN**. Its accessible label identifies the destination language. No language control appears in the external website header.

Arabic sets `lang="ar"` and `dir="rtl"` on the document and the workspace. The header, account controls, sidebar, forms, card alignment, tab order and directional spacing follow RTL. Arabic fonts and line heights are applied throughout. Nutrient-map zone positions remain stable so switching language does not change the spatial meaning of a recorded map. Email, password, numeric and native date inputs keep appropriate entry direction and their original values.

## State, records and formatting

The tab stores only its language preference at `sessionStorage['nabta.language.v1']`; it defaults to English. Reload restores it on both the login screen and the authenticated dashboard. Separate fresh browser tabs retain independent preferences. This does not update the profile's preferred_language column or any other database record.

Switching language performs a local render. It does not sign in/out, refresh tokens, request RPC/table data, submit commands, change selected record IDs, pause simulations or alter authorization. Unsubmitted inputs, selects, checkboxes, range values, expanded forms, scroll position and validation state are restored. A typed login password is held only transiently in memory while restoring that form; it is never written to language storage or logs. Show/hide state is retained.

Known status, role, growth-stage, equipment, contract, scan and command codes have display labels; their raw values in payloads and filters stay unchanged. Date/time output uses the Africa/Cairo timezone and Egyptian locale. Arabic numbers, percentages, Egyptian pounds, kilograms and feddans are formatted for display. Editable numeric/date values remain browser-compatible; CSV values retain canonical numeric data and record IDs while headings follow the selected language.

Translation templates keep dynamic record values separate from interface phrases. Names and saved text are escaped and inserted as values, not translated as dictionary keys. Known generated preparation instructions and system report/alert explanations are translated only through explicit code/label allowlists. Custom task descriptions, correction notes and other historical free text remain as recorded.

## Remaining original-language content

- User and database names: people, farms, locations, seasons, crop/product names, equipment models and serial numbers, zone/block identifiers and other proper names remain as entered. The same applies when a saved name equals an English UI phrase such as “Home” or “Report”.
- User-entered reasons, maintenance issues, custom task/alert descriptions and resolution notes remain in their original language. The app does not machine-translate historical records.
- Unknown future status or stage codes display their original code until an explicit reviewed label is added. Known current codes are mapped.
- Browser-owned date-picker menus, password-manager prompts and native confirmation-dialog buttons use the browser/operating-system language. Nabta's confirmation text and field-validation messages are localized. Technical IDs, email addresses, CSV, N/P/K symbols and the original Nabta logo remain recognizable.
- Repository documentation, developer tooling and the isolated test runner's diagnostic output remain English. They are not agricultural application screens.

## Actual validation

The executable local checks are [integration.js](../frontend/tests/integration.js) and [language.js](../frontend/tests/language.js), using the existing isolated PostgreSQL fixture and an Auth double. Start them using the [Frontend testing guide](Frontend-testing-guide.md#isolated-automated-checks). They never call the hosted project.

Validation checks include all **18 tabs × 2 languages**, unchanged Auth/RPC/table request counters during switches, preserved forms and selected IDs, login/password visibility, Arabic validation, preference/session reload, localized numbers/currency/dates, known/unknown status labels and preservation of dictionary-colliding database names. Arabic Owner approvals, Manager revisions, Executor loading and Operator steps run against real isolated SQL. Pending-receipt replay and automatic simulation continue across language changes. The existing complete/partial/follow-up workflow and authorization regression remain part of the same runner.

The final completed regression passed **128 assertions across all 34 command kinds**, including the **36 tab/language combinations**. A further **36 responsive view checks at 390px** passed after the final CSS adjustment. The dictionary audit found zero missing keys. Official-SDK empty-session login previews, independent fresh-tab preferences and Arabic desktop/mobile visual reviews also passed. Details are recorded in [Frontend testing evidence](Frontend-testing-guide.md#arabicenglish-extension). Auth is simulated in the workflow suite; actual hosted Auth/API and real-device testing remain manual.

The subsequent toggle-placement adjustment passed **114 focused local checks**: all 18 tabs plus login, both languages, at 320px, 390px and 1440px. These verified the single alternate-language button, internal header location, profile adjacency, RTL mirroring, no title/icon overlap or horizontal overflow, unchanged forms/session identity and no Auth/RPC/table request from switching. Login preference reload passed. The focused run sent **zero business commands**. English/Arabic mobile screenshots were reviewed. The earlier 128-assertion workflow suite was not rerun for this placement-only change; its selectors were updated for the single action button. Database, backend, API/Auth/session/simulation modules and PowerShell scripts remain unchanged.

## Maintenance and manual checks

Add interface phrases to the single dictionary and use `t`, the parameterized `text` tag or the static-markup helpers. Do not translate a raw record name or note by passing it to `t`. Add known enum labels to the code map without changing stored codes. Unknown keys have an English fallback and appear in `NabtaI18n.missing` for local diagnostics; the tested interface should leave this list empty.

For a manual hosted check, open four fresh tabs with the existing accounts and real passwords. In each tab visit all authorized pages in both languages, enter an unsaved form, switch languages, refresh, and confirm the account, role, selected records and saved progress remain unchanged. Exercise the [existing workflow walkthrough](Frontend-testing-guide.md#manual-end-to-end-live-walkthrough) deliberately; do not create hosted records merely to check language selection. Verify mobile Safari, native browser dialogs, browser-specific date input and assistive technology before deployment.
