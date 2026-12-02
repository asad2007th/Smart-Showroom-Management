# Running the audit tests

Run the Flask regression suite with `python -B -m unittest discover -s Extras/tests -v`.

Use a **fresh SmartShowroom_Test** for live tests. Confirm it does not exist on the chosen instance. Stage copies of the six setup SQL scripts in a separate folder and replace every literal `SmartShowroom_24I2126` with `SmartShowroom_Test` in those copies. Verify the modified database name before executing the staged files in the order given in the root README. Leave the project scripts intact.

Set `SHOWROOM_SERVER` to the test instance and `SHOWROOM_DATABASE=SmartShowroom_Test` in PowerShell.

```powershell
$env:SHOWROOM_DATABASE = 'SmartShowroom_Test'
python -B Extras/verify_app.py
python -B Extras/verify_database.py
```

The first test provisions random passwords for test accounts and exercises the Flask application and live SQL together. The second test uses independent SQL connections and writes disposable scenario records. Run both against fresh seed data for comparable results. Drop the disposable database when finished after confirming its name and server. Keep the project database and the test database separate.

For browser checks, install Playwright with `python -m pip install playwright`, ensure Microsoft Edge is installed, then run `python -B Extras/tests/verify_browser.py`. It starts Flask on an ephemeral loopback port and generates new passwords in the disposable database.
