from flask import Flask, render_template
import db

app = Flask(__name__)

@app.route("/")
def index():
    activities = db.query("SELECT title, cost_per_person FROM Activity")
    return render_template("index.html", activities=activities)

if __name__ == "__main__":
    app.run(debug=True)