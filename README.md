# Basic info

Assignment name: Database Management Final Project
Author name(s): Benjamin Chan
Estimated time to complete: 5.5 hours

# AI usage

I used AI for building my front end and debugging. Specifically in creating html files that could the display the info I queried from my databases.

# References

- [Use of flask learned from geeks for geeks](https://www.geeksforgeeks.org/python/python-introduction-to-web-development-using-flask/)
- [AI Chat listen here](https://claude.ai/share/6fd0b654-6ccd-4011-a8d0-81b5b437ea7f)

# Notes

No known bugs/issues, workarounds, usage hints, etc.

## Setup

All commands are run from the project folder.

### 1. Create a virtual environment and install packages

macOS / Linux:

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

Windows (Command Prompt):

```bat
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
```

### 2. Create the database

**Option A: restore the submitted dump (recommended).**

```bash
mysql -u root -p -e "CREATE DATABASE activity_machine CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mysql -u root -p activity_machine < data-dump.sql
```

**Option B: build it from the source scripts.** `schema.sql` drops and recreates the
`activity_machine` database, so it is safe to re-run.

```bash
mysql -u root -p < sql/schema.sql
mysql -u root -p < sql/seed.sql
```

Check that it worked. You should see 9 tables plus the view `v_outing_details`:

```bash
mysql -u root -p activity_machine -e "SHOW FULL TABLES;"
```

### 3. Configure the connection

Copy `.env.example` to `.env` (macOS / Linux: `cp .env.example .env`, Windows: `copy .env.example .env`)
and edit it:

```
DB_HOST=127.0.0.1
DB_USER=root
DB_PASSWORD=your_mysql_password
DB_NAME=activity_machine
SECRET_KEY=any-long-random-text
```

### 4. Run the app

```bash
flask --app app run --port 5001
```

Open <http://127.0.0.1:5001>. (Port 5001 is used because macOS reserves port 5000 for AirPlay.)

### 5. Log in

There are no passwords. A login needs a **username and the email on the same account**.

| Username | Email               | Role in the sample data                       |
| -------- | ------------------- | --------------------------------------------- |
| Ben      | ben@example.com     | Admin of Weekend Crew, member of Family Fun   |
| Jeffrey  | jeffrey@example.com | Member of Weekend Crew and Church Youth Group |
| Jake     | jake@example.com    | Member of Weekend Crew and Church Youth Group |
| Maria    | maria@example.com   | Admin of Family Fun                           |
| Sam      | sam@example.com     | Admin of Church Youth Group                   |

New accounts can be made from the **Create an account** link on the login page.
