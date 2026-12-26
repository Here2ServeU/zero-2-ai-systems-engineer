# Chapter 02: Your First Tiny AI Experiment

7 small steps · Runs free on your laptop · Matches Chapter 02 in the book

> **Core idea:** Show it examples. Hide some for the quiz.

**Before you start:** open your terminal, and go to the course folder, `zero-2-ai-systems-engineer`.
**Remember this?** What does the computer run: what you see, or what you saved? *(What you saved.)*
Type every command exactly as written.

## The story

Imagine you want to teach a friend to spot a fake $20 bill. You don't hand them a rulebook.
Instead, you show them lots of real bills and lots of fake ones until they start noticing the
pattern themselves. That's exactly what we'll do here, except our "friend" is the computer.

We'll make a pretend pile of purchases, mark which ones are sneaky fakes, and let the computer
**learn from examples** which ones look like trouble. Then we'll quiz it on purchases it has
never seen and check how well it did. That's a whole machine-learning experiment, in miniature.

**Your station:** teach the computer from examples. It's station 2 of 6 on the way to the bank.

```text
set up -> [FIRST TRY] -> judge fairly -> keep notes -> front desk -> pack it
```

**Three steps today:**

1. **Make** 1,000 pretend purchases
2. **Train** a model on most of them
3. **Quiz** it on the ones it never saw

## Your path

| Step | What you do |
|:-:|---|
| 1 | Go to this chapter's project folder |
| 2 | Make a clean toolbox just for this project |
| 3 | Install the three helpers we need |
| 4 | Move into the code folder |
| 5 | Make the pretend pile of purchases |
| 6 | Teach the computer and grade it |
| 7 | Read your handwritten experiment log |

## What you will build

A program that invents 1,000 pretend purchases, teaches the computer to spot the fake ones,
then grades itself and writes the score into a little log file. You'll see something like:

```
Generated 1000 rows, 18 fraud
Acc:1.000 Pre:1.000 Rec:1.000
Logged to logs/experiments.txt
```

(Your exact numbers may differ a little — that's normal.)

---

## New words

| Word | Plain words |
|---|---|
| **Dataset** | A table of examples, like a spreadsheet with rows and columns. |
| **Model** | A pattern-spotter that learns from examples and then guesses on new ones. |
| **Train/test split** | Splitting examples into two piles: most to study, some kept hidden to quiz with. |

<details>
<summary>More words, for later in this chapter</summary>

- **AI / ML** — software that learns patterns from examples instead of being told every rule.
- **Train** — let the model study the examples so it can guess well later.
- **Fraud** — fake or sneaky purchases that should not happen. This is what we're hunting.
- **Accuracy / precision / recall** — three ways to measure how good the model's guesses are.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Let's do it, one small step at a time

### Step 1 — Go to this chapter's project folder

The real code lives in the book's chapter folder. Open your **terminal** and move into it:

```bash
cd chapter-02-data
```

**What you should see:** your terminal prompt now shows you're inside `chapter-02-data`.

> If you're not sure where you are, type `ls` to list what's around you. You should see a
> `src` folder and a `README.md`.

### Step 2 — Make a clean toolbox just for this project

A **virtual environment (venv)** is a private toolbox so this project's helpers don't bump
into anything else on your computer. Create one and turn it on:

**Windows (PowerShell, the VS Code terminal)**, one line at a time:

```powershell
py -3.13 -m venv venv
.\venv\Scripts\Activate.ps1
python ../chapter-01-setup/check_setup.py
```

**Windows (Git Bash)**: if your prompt ends in `$`, use these instead:

```bash
py -3.13 -m venv venv
source venv/Scripts/activate
python ../chapter-01-setup/check_setup.py
```

> With `(venv)` on, start scripts with **`python`**, not `py`. `py` can pick a different Python that
> doesn't have your helpers.

**Mac / Linux:**

```bash
python3.13 -m venv venv
source venv/bin/activate
python ../chapter-01-setup/check_setup.py
```

**What you should see:** your prompt now starts with `(venv)`, and the check ends with `READY`. If you
see `NOT READY` or a red error, stop and use the [Windows install help](../chapter-01-setup/README.md#windows-install-help) before installing.

### Step 3 — Install the three helpers we need

We need three free helper toolkits. **Install** them with one command:

```bash
python -m pip install pandas scikit-learn numpy
```

**What you should see:** lots of lines scrolling by, ending in something like
`Successfully installed pandas... scikit-learn... numpy...`.

- `pandas` builds and reads tables (think spreadsheets in code).
- `scikit-learn` is the learning toolkit — it holds our pattern-spotter.
- `numpy` makes random numbers, which we'll use to invent fake purchases.

### Step 4 — Move into the code folder

```bash
cd src
```

**What you should see:** you're now inside `src`, where the two program files live
(`generate_data.py` and `train_model.py`).

### Step 5 — Make the pretend pile of purchases

**Guess first:** out of 1,000 purchases, how many will be fraud?

Run the first program. It invents 1,000 fake purchases and saves them as a table:

```bash
python generate_data.py
```

**What you should see:**

```
Generated 1000 rows, 18 fraud
```

That tells you it made 1,000 purchases and 18 of them are sneaky fakes. The table is saved
to a new file, `data/transactions.csv`.

**What this program says, in plain words** (open `generate_data.py` in VS Code to follow along):

1. `import pandas as pd` / `import numpy as np, os` — Borrow the three helper toolkits we installed.
2. `np.random.seed(42)` — Tell the random-number maker to always roll the *same* dice, so you
   and a friend get the exact same pretend data every time.
3. `n = 1000` — We want 1,000 pretend purchases.
4. `amounts = np.random.exponential(scale=200, size=n)` — Make 1,000 dollar amounts. Most are
   small, a few are big, just like real shopping.
5. `times = np.random.uniform(0, 24, size=n)` — Give each purchase a time of day (0 to 24 hours).
6. `is_fraud = ((amounts > 800) & (times < 6)).astype(int)` — The rule for "fake": if a purchase
   is over **$800** *and* happens before **6 in the morning**, mark it as **fraud** (`1`).
   Everything else is okay (`0`).
7. `df = pd.DataFrame({...})` — Put the amount, time, and the fraud label into one tidy
   **dataset** with three columns.
8. `os.makedirs('../data', exist_ok=True)` — Make a `data` folder to keep the table in.
9. `df.to_csv('../data/transactions.csv', index=False)` — Save the table to a file.
10. `print(...)` — Say out loud how many rows we made and how many were fraud.

### Step 6 — Teach the computer and grade it

Now run the second program. It reads the table, lets the **model** study it, then quizzes it:

```bash
python train_model.py
```

**What you should see:** two lines, something like:

```
Acc:1.000 Pre:1.000 Rec:1.000
Logged to logs/experiments.txt
```

**What this program says, in plain words** (open `train_model.py` to follow along):

1. `import ...` — Borrow toolkits for tables, dates, and the learning robot.
2. `df = pd.read_csv('../data/transactions.csv')` — Open the table we made in Step 5.
3. `X = df[['amount', 'time']]` — `X` is the *clues* we learn from: the amount and the time.
4. `y = df['is_fraud']` — `y` is the *answer* we want to guess: fraud or not.
5. `train_test_split(... test_size=0.2 ...)` — This is the **train/test split**. Put 80% of the
   examples in a "study" pile and keep 20% hidden in a "quiz" pile. Like studying most of your
   flashcards, then testing yourself on the rest you haven't seen.
6. `model = DecisionTreeClassifier(max_depth=5, random_state=42)` — Build a **decision tree**:
   a robot that plays a game of yes/no questions ("Is the amount over $800? Is the time before
   6am?"). `max_depth=5` means it may ask at most 5 questions in a row.
7. `model.fit(X_tr, y_tr)` — Let the robot study the study pile. **This is training.**
8. `y_pred = model.predict(X_te)` — Ask the robot to guess on the quiz pile it never saw.
9. The three scores:
   - `accuracy_score` → **accuracy**: how often it was right overall (like a test grade).
   - `precision_score` → **precision**: when it yelled "fraud!", how often it was really right.
   - `recall_score` → **recall**: of all the real fraud, how much did it catch.
10. `print(f'Acc:... Pre:... Rec:...')` — Show those three scores on the screen.
11. `os.makedirs('../logs', ...)` and the `with open(...)` block — Make a `logs` folder and
    *add* (not replace) one line with today's date and the three scores to `experiments.txt`.
    Every run leaves its own line, so you build up a history by hand.

> **Why three scores, not one?** Fraud is rare. A lazy model could say "nothing is fraud ever"
> and still be right 98% of the time (high accuracy!) while catching zero fraud (recall = 0).
> That's why precision and recall matter — they show what accuracy hides.

> **A perfect score?** Don't trust it yet. Our pretend fraud follows one simple rule, so it's easy to find. Real fraud isn't.

### Step 7 — Read your handwritten experiment log

Every run added a line to a log file. Look at it:

```bash
cat ../logs/experiments.txt
```

**What you should see:** one line per run, each with a date/time and the three scores, like:

```
2026-06-15 23:21|acc=1.000|prec=1.000|rec=1.000
```

This little file is your experiment notebook — kept by hand for now. In **Chapter 04** you'll
swap this manual file for a tool that keeps the notebook for you automatically.

---

## Break it, then fix it

In `train_model.py`, change `max_depth=5` to `max_depth=1`. Now the model may ask only one question. Run it:

```bash
python train_model.py
```

**You should see:**

```text
Acc:0.970 Pre:0.000 Rec:0.000
```

Look closely. **It's right 97% of the time, and it caught no fraud at all.** That's why one score is never enough. Change it
back to `5`, and run it again. (A long yellow warning is fine. It says the model never answered "fraud".)

## Lab

**Your job:** change one thing at a time, and watch the scores.

- **Catch more fraud.** In `generate_data.py`, change `n = 1000` to `n = 5000` and rerun
  both programs. How many are fraud now? The scores stay perfect, because our pretend rule is an easy one.
- **Change the fraud rule.** Change `amounts > 800` to `amounts > 400` in `generate_data.py`,
  rerun both, and watch the fraud count go up.
- **Build up your log.** Run `python train_model.py` three times, then `cat ../logs/experiments.txt`.
  Notice it now has three lines. You're keeping a history by hand.

## Checkpoint

Run `python generate_data.py`, then `python train_model.py`.

**You should see** `18 fraud`, and `Rec:1.000`.

## Stuck?

| You see | What it means, and what to do |
|---|---|
| `python: command not found` | Try `python3` instead. On Windows use `python`. |
| `Encountered error while generating package metadata` (pandas) | Your Python is too new, too old, 32-bit or ARM, so nothing was installed. See the [Windows install help](../chapter-01-setup/README.md#windows-install-help). |
| `No module named pandas` (or sklearn / numpy) | Your toolbox isn't on, or the helpers aren't installed. Make sure your prompt shows `(venv)`, then redo Step 2 and Step 3. |
| `No such file or directory: '../data/transactions.csv'` | You ran `train_model.py` before `generate_data.py`. Run `python generate_data.py` first. |
| `can't open file 'generate_data.py'` | You're in the wrong folder. Make sure you did `cd src` (Step 4). Type `ls` to confirm you see the `.py` files. |
| Precision or recall shows `0.000` | The model never answered "fraud". Check that `max_depth` is back to `5` in `train_model.py`, and run it again. |

## Self-check

1. Why hide some examples from the model?
2. A model is 97% right, and its recall is 0. Is it good?

<details><summary>Answers</summary>

1. So the quiz is fair. It must answer on purchases it never saw.
2. No. It missed every fraud.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "I hide some examples because..."

## What you just learned

- A **dataset** is just a table of examples, and you can make one in code.
- A **model** learns patterns from examples — this is **machine learning**.
- **Training** is letting the model study; the **train/test split** keeps the quiz fair.
- A **decision tree** decides by asking yes/no questions.
- **Accuracy**, **precision**, and **recall** measure quality in three different ways, and you
  need more than just accuracy when the thing you're hunting (fraud) is rare.
- You kept an experiment log by hand — a habit Chapter 04 will automate.

## Your win

**You trained a model, and gave it a fair quiz.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 03: Teach the Computer to Spot Trouble](../chapter-03-models/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
