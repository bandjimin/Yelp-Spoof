import os, io, csv
from datetime import date
from functools import wraps

import pymysql
from flask import (Flask, render_template, request, redirect, url_for,
                   session, flash, abort, Response)

import db  # loads .env for you

app = Flask(__name__)
app.secret_key = os.getenv("SECRET_KEY")


# ---------- helpers ----------

def login_required(f):
    @wraps(f)
    def wrapper(*args, **kwargs):
        if "user_id" not in session:
            return redirect(url_for("login"))
        return f(*args, **kwargs)
    return wrapper


def get_role(group_id):
    """The logged-in user's role in this group, or None if not a member."""
    rows = db.query("SELECT role FROM Group_Member WHERE group_id = %s AND user_id = %s",
                    (group_id, session["user_id"]))
    return rows[0]["role"] if rows else None


def require_member(group_id):
    role = get_role(group_id)
    if role is None:
        abort(403)
    return role


def require_admin(group_id):
    if require_member(group_id) != "admin":
        abort(403)


def get_group_name(group_id):
    rows = db.query("SELECT name FROM Social_Group WHERE group_id = %s", (group_id,))
    if not rows:
        abort(404)
    return rows[0]["name"]

def fetch_activities(max_cost=None, category=None):
    return db.query("""
        SELECT a.activity_id, a.title, a.cost_per_person,
               l.name AS location, l.city
        FROM Activity a
        JOIN Location l ON l.location_id = a.location_id
        WHERE (%s IS NULL OR a.cost_per_person <= %s)
          AND (%s IS NULL OR EXISTS (
                SELECT 1 FROM Activity_Category ac
                JOIN Category c ON c.category_id = ac.category_id
                WHERE ac.activity_id = a.activity_id AND c.name = %s))
        ORDER BY a.cost_per_person, a.title""",
        (max_cost, max_cost, category, category))


# ---------- accounts ----------

@app.route("/", methods=["GET", "POST"])
def login():
    error = None
    if request.method == "POST":
        username = request.form["username"].strip()
        email = request.form["email"].strip().lower()
        rows = db.query("SELECT user_id FROM Users WHERE username = %s AND email = %s",
                        (username, email))
        if rows:
            session["user_id"] = rows[0]["user_id"]
            return redirect(url_for("groups"))
        error = "No account matches that username and email."
    return render_template("login.html", error=error)


@app.route("/register", methods=["GET", "POST"])
def register():
    error = None
    if request.method == "POST":
        try:
            db.execute("INSERT INTO Users (username, email) VALUES (%s, %s)",
                       (request.form["username"].strip(),
                        request.form["email"].strip().lower()))
            return redirect(url_for("login"))
        except pymysql.err.IntegrityError:
            error = "That username or email is already taken."
    return render_template("register.html", error=error)


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


# ---------- groups ----------

@app.route("/groups")
@login_required
def groups():
    rows = db.query("""
        SELECT g.group_id, g.name, gm.role,
            COUNT(o.outing_id) AS upcoming_count
        FROM Group_Member gm
        JOIN Social_Group g ON g.group_id = gm.group_id
        LEFT JOIN Outing o ON o.group_id = g.group_id
                AND o.status = 'planned'
                AND o.scheduled_date >= CURDATE()
        WHERE gm.user_id = %s
        GROUP BY g.group_id, g.name, gm.role
        ORDER BY g.name""", (session["user_id"],))
    return render_template("groups.html", groups=rows)


@app.route("/partials/email-row")
@login_required
def email_row():
    return render_template("partials/email_row.html")


@app.route("/groups/new", methods=["GET", "POST"])
@login_required
def group_new():
    error = None
    if request.method == "POST":
        name = request.form["name"].strip()
        emails = {e.strip().lower() for e in request.form.getlist("emails") if e.strip()}
        if not name:
            error = "Give the group a name."
        else:
            found = db.query("SELECT user_id, email FROM Users WHERE email IN %s",
                             (tuple(emails),)) if emails else []
            matched = {r["email"].lower(): r["user_id"] for r in found}
            bounced = sorted(emails - set(matched))
            me = session["user_id"]

            conn = db.connect()
            try:
                with conn.cursor() as cur:
                    cur.execute("INSERT INTO Social_Group (name, created_by) VALUES (%s, %s)",
                                (name, me))
                    group_id = cur.lastrowid
                    cur.execute("INSERT INTO Group_Member (group_id, user_id, role) "
                                "VALUES (%s, %s, 'admin')", (group_id, me))
                    for uid in set(matched.values()) - {me}:
                        cur.execute("INSERT INTO Group_Member (group_id, user_id) "
                                    "VALUES (%s, %s)", (group_id, uid))
                conn.commit()
            except Exception:
                conn.rollback()
                raise
            finally:
                conn.close()

            if bounced:
                flash("Group created, but these emails were not recognized and were not "
                      "added: " + ", ".join(bounced))
            return redirect(url_for("groups"))
    return render_template("group_new.html", error=error)


@app.route("/groups/<int:group_id>")
@login_required
def group_detail(group_id):
    role = require_member(group_id)
    name = get_group_name(group_id)
    members = db.query("""
        SELECT u.username, u.email, gm.role
        FROM Group_Member gm
        JOIN Users u ON u.user_id = gm.user_id
        WHERE gm.group_id = %s
        ORDER BY u.username""", (group_id,))
    upcoming = db.query("""
        SELECT o.outing_id, a.title, l.name AS location, l.city, o.scheduled_date
        FROM Outing o
        JOIN Activity a ON a.activity_id = o.activity_id
        JOIN Location l ON l.location_id = a.location_id
        WHERE o.group_id = %s AND o.status = 'planned' AND o.scheduled_date >= CURDATE()
        ORDER BY o.scheduled_date""", (group_id,))
    past = db.query("""
        SELECT o.outing_id, a.title, l.name AS location, l.city,
               o.scheduled_date, o.status
        FROM Outing o
        JOIN Activity a ON a.activity_id = o.activity_id
        JOIN Location l ON l.location_id = a.location_id
        WHERE o.group_id = %s
          AND (o.scheduled_date < CURDATE() AND o.status = 'done')
        ORDER BY o.scheduled_date DESC""", (group_id,))
    return render_template("group_detail.html", group_id=group_id, group_name=name,
                           role=role, upcoming=upcoming, past=past, members=members, today=date.today().isoformat())

@app.route("/outings/<int:outing_id>/reschedule", methods=["POST"])
@login_required
def outing_reschedule(outing_id):
    rows = db.query("""
        SELECT a.group_id, o.status
        FROM Outing o
        JOIN Activity a ON a.activity_id = o.activity_id
        WHERE o.outing_id = %s""", (outing_id,))
    if not rows:
        abort(404)
    require_admin(rows[0]["group_id"])

    refresh = ("", 200, {"HX-Refresh": "true"})   # tells HTMX to reload the page
    if rows[0]["status"] != "planned":
        flash("Only planned outings can be moved.")
        return refresh
    try:
        when = date.fromisoformat(request.form.get("scheduled_date", ""))
    except ValueError:
        flash("Pick a valid date.")
        return refresh
    if when < date.today():
        flash("Pick a date today or later.")
        return refresh

    try:
        db.execute("UPDATE Outing SET scheduled_date = %s "
                   "WHERE outing_id = %s AND status = 'planned'", (when, outing_id))
        flash("Outing moved.")
    except pymysql.err.IntegrityError:
        flash("That activity already has an outing on that date.")
    return refresh

# ---------- outings (admins only) ----------

@app.route("/groups/<int:group_id>/outings/new")
@login_required
def outing_new(group_id):
    require_admin(group_id)
    return render_template(
        "outing_new.html", group_id=group_id, group_name=get_group_name(group_id),
        categories=db.query("SELECT name FROM Category ORDER BY name"),
        activities=fetch_activities(), today=date.today().isoformat())


@app.route("/groups/<int:group_id>/outings/search")
@login_required
def outing_search(group_id):
    require_admin(group_id)
    max_cost = request.args.get("max_cost") or None
    category = request.args.get("category") or None
    return render_template("partials/_activity_options.html",
                           activities=fetch_activities(max_cost, category))


@app.route("/groups/<int:group_id>/outings", methods=["POST"])
@login_required
def outing_create(group_id):
    require_admin(group_id)
    back = redirect(url_for("outing_new", group_id=group_id))

    activity_id = request.form.get("activity_id")
    date_str = request.form.get("scheduled_date", "")
    if not activity_id:
        flash("Pick an activity first.")
        return back
    try:
        when = date.fromisoformat(date_str)
    except ValueError:
        flash("Pick a valid date.")
        return back
    if when < date.today():
        flash("Pick a date today or later.")
        return back

    try:
        db.execute("INSERT INTO Outing (group_id, activity_id, scheduled_date) VALUES (%s, %s, %s)",
                   (group_id, activity_id, when))
    except pymysql.err.IntegrityError:
        flash("That activity is already scheduled for that date.")
        return back
    flash("Outing scheduled.")
    return redirect(url_for("group_detail", group_id=group_id))

@app.route("/groups/<int:group_id>/outings.csv")
@login_required
def outings_csv(group_id):
    require_member(group_id)
    rows = db.query("""
        SELECT scheduled_date, title, location, city, cost_per_person, status
        FROM v_outing_details
        WHERE group_id = %s AND status <> 'cancelled'
        ORDER BY scheduled_date""", (group_id,))

    buffer = io.StringIO()                      # an in-memory text file
    writer = csv.writer(buffer)
    writer.writerow(["Date", "Activity", "Location", "City", "Cost per person", "Status"])
    for r in rows:
        writer.writerow([r["scheduled_date"], r["title"], r["location"],
                         r["city"], r["cost_per_person"], r["status"]])

    return Response(
        buffer.getvalue(),
        mimetype="text/csv",
        headers={"Content-Disposition":
                 f'attachment; filename="group_{group_id}_outings.csv"'})

@app.route("/outings/<int:outing_id>/cancel", methods=["POST"])
@login_required
def outing_cancel(outing_id):
    rows = db.query("""
        SELECT o.group_id
        FROM Outing o
        WHERE o.outing_id = %s""", (outing_id,))
    if not rows:
        abort(404)
    require_admin(rows[0]["group_id"])      # only this group's admins
    db.execute("UPDATE Outing SET status = 'cancelled' "
               "WHERE outing_id = %s AND status = 'planned'", (outing_id,))
    return ""   # empty 200: HTMX swaps the row away

if __name__ == "__main__":
    app.run(debug=True)