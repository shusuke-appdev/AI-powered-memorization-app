# memorization_app Repository Notes

## Product and Data

- Read `progress.md` before non-trivial work. Distinguish the React/Vite client in `web/` from the Python 3.12 Streamlit paths. Check the current checkout before choosing a validation route.
- For ordinary card or review changes, follow the affected workflow and tests. Reserve `python-pro` for advanced Python concerns.
- Keep Supabase credentials server-side and never expose or log secret values.
- Health checks must remain read-only.
- Live smoke tests use the `codex-maintenance` account and must clean up their temporary records; never assume another user is a test account.
- Preserve `daily_assignments` compatibility and the documented fallback when its migration is not present.

## Validation

- For Web changes, use Node >=22.18 in `web/` and run `npm test` and `npm run build`. Check browser prerequisites before UI tests. Validate both consumers when shared data contracts change.
- The standard local release gate is `.venv\Scripts\python.exe scripts\check.py`.
- Credentialed Supabase live smoke is a separate close-out check when the changed path requires it.
