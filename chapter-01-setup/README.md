# Chapter 01: Set Up Your Computer and Say Hello

7 small steps · Runs free on your laptop · Matches Chapter 01 in the book

> **Core idea:** A program is a list of small steps. The computer does exactly what you type.

**Before you start:** open [START-HERE.md](../START-HERE.md), and watch the setup video for your computer.
Type every command exactly as written.

## The story

Think of the computer as a friend who only does *exactly* what you tell it — no more, no
less. To give it instructions, you need three things:

1. **A language to speak** — we use **Python**, which reads almost like English.
2. **A place to write** — an editor called **VS Code**.
3. **A way to save your work safely** — a tool called **Git**.

In this chapter you'll install those three, then write your very first program: one that makes
the computer say hello to you. That's it. Small on purpose.

**Your station:** set up your tools. It's station 1 of 6 on the way to the bank.

```text
[SET UP] -> first try -> judge fairly -> keep notes -> front desk -> pack it
```

**Three steps today:**

1. **Install** three tools: Python, VS Code and Git
2. **Write** three lines of code
3. **Run** them, and read your own name

## Your path

| Step | What you do |
|:-:|---|
| 1 | Install Python |
| 2 | Install VS Code (your writing app) |
| 3 | Find your Terminal |
| 4 | Install Git (saves your work safely) |
| 5 | Make a folder for this chapter |
| 6 | Write your first program |
| 7 | Run it |

## What you will build

A program called `hello.py` that prints two friendly lines:

```
Hello, Sam!
Let's build something real.
```

(You'll use your own name instead of Sam.)

---

## New words

| Word | Plain words |
|---|---|
| **Python** | The language we write programs in. |
| **Terminal** | A text window where you type commands instead of clicking buttons. |
| **Run** | To make the computer actually *do* what your program says. |

<details>
<summary>More words, for later in this chapter</summary>

- **VS Code** — the app where we write our code.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Let's do it, one small step at a time

> **Prefer a video?** Steps 1, 2 and 4 are shown click by click here:
> [Mac](https://www.youtube.com/watch?v=8ZIiXg4XOY0) (about 16 min) ·
> [Windows](https://www.youtube.com/watch?v=f091sbQSv7I) (about 28 min).

### Step 1 — Install Python

> **Install Python 3.13, not the newest one.** The big yellow **Download Python** button (the one in
> the videos) gives you the newest Python. Some packages in this course don't support it yet, and
> their install fails in Chapter 04. Already have a newer Python? Keep it, and install 3.13 next to it.

**Windows:** open **PowerShell** from the Start menu and run this line. It is the same for every PC,
including ARM ones (such as Snapdragon laptops):

```powershell
winget install --exact --id Python.Python.3.13 --architecture x64
```

Then **close PowerShell and VS Code and open them again**, so they notice the new Python.

*No `winget`?* Go to **python.org/downloads/windows**, find the newest **Python 3.13** that offers
**Windows installer (64-bit)**, and tick **"Add python.exe to PATH"** before clicking Install.

**Mac:** go to **python.org/downloads/macos**, download the newest **Python 3.13** installer, and click
through it.

**Check it worked.** Open your **Terminal** (see Step 3 if you don't know how) and type:

```bash
py -3.13 --version       # Windows
python3.13 --version     # Mac / Linux
```

**What you should see:** `Python 3.13.` and one more number.

### Step 2 — Install VS Code (your writing app)

1. Go to **code.visualstudio.com** and click **Download**.
2. Install it like any normal app.
3. Open VS Code. When it asks to install the **Python extension**, say **yes** — it makes
   writing Python much friendlier.

### Step 3 — Find your Terminal

The terminal is where you'll tell the computer to *run* your programs.

- **The easy way:** inside VS Code, click the top menu **Terminal → New Terminal**. A text
  panel opens at the bottom. That's it.
- Mac also has a separate **Terminal** app; Windows has **PowerShell**. Either works, but the
  VS Code one is simplest because it sits right next to your code.

### Step 4 — Install Git (saves your work safely)

1. Go to **git-scm.com/downloads**, pick your system, and install.
2. Check it worked — in the terminal type:

   ```bash
   git --version
   ```

   **What you should see:** something like `git version 2.42.0`.

> Don't worry about *using* Git yet. We just want it installed. You'll learn to save and share
> your work in a later chapter.

### Step 5 — Make a folder for this chapter

In the terminal, type these one at a time:

```bash
mkdir hello-project
cd hello-project
```

- `mkdir hello-project` makes a new **folder** called `hello-project`.
- `cd hello-project` moves you *into* that folder, so your work lands there.

### Step 6 — Write your first program

1. In VS Code, open the `hello-project` folder (**File → Open Folder**).
2. Make a new file called **`hello.py`** (File → New File, then save it with that name).
3. Type these three lines exactly (use **your** name):

   ```python
   name = "Sam"
   print(f"Hello, {name}!")
   print("Let's build something real.")
   ```

**What each line says, in plain words:**

1. `name = "Sam"` — Put the word *Sam* into a labeled box called `name`. (A labeled box is a
   **variable**. You can put anything in it.)
2. `print(f"Hello, {name}!")` — `print` means "say this on the screen." The `{name}` part
   means "look inside the box and use what's there," so it says **Hello, Sam!**
3. `print("Let's build something real.")` — Say one more line on the screen.

4. **Save the file** (Ctrl+S, or Cmd+S on Mac). Saving matters — the computer runs the *saved*
   version.

### Step 7 — Run it

**Guess first:** what will the first line on your screen say?

In the terminal (make sure you're inside `hello-project`), type:

```bash
python3.13 hello.py     # Mac / Linux
py -3.13 hello.py       # Windows
```

**What you should see:**

```
Hello, Sam!
Let's build something real.
```

You just wrote and ran a real program. Every giant system later in this book is built from
small steps exactly like this one: make a file, write code, save, run it.

---

## Break it, then fix it

In `hello.py`, delete the last quotation mark in line 1, so it says `name = "Sam`. Save, and run it again.

**You should see** the line that broke, and what's wrong with it:

```text
    name = "Sam
           ^
SyntaxError: unterminated string literal (detected at line 1)
```

"Unterminated string" means "you opened a quote and never closed it". Put the mark back, save, and run it. **An error is a
note, not a failure.** Read the last line first.

## Lab

**Your job:** make the program yours.

- **Change the name.** Put your best friend's name in the box and run it again.
- **Add a third line.** Make it print your favorite food. (Hint: copy a `print(...)` line.)
- **Break it on purpose.** Delete one of the quotation marks and run it. Read the error.
  Then put the mark back. Seeing errors — and fixing them — is a normal part of coding.

## Checkpoint

Run `hello.py` once more.

**You should see** your own name, and at least one line you wrote yourself.

## Stuck?

| You see | What it means, and what to do |
|---|---|
| `python3.13: command not found` (or `py` not found on Windows) | Python 3.13 isn't installed, or the terminal was open before you installed it. Close and reopen the terminal; if that doesn't help, redo Step 1. |
| `can't open file 'hello.py'` | You're not in the right folder. Type `cd hello-project` first, or check the file is really named `hello.py` (not `hello.py.txt`). |
| `SyntaxError` | A typo. Most often a missing quote `"` or parenthesis `)`. Compare your three lines to the example, character by character. |
| Nothing prints | Make sure you *saved* the file before running it. |

### Windows install help

For Chapters 02–05, when making the toolbox or `pip install` fails. When there are many errors, **fix the
first one**: `No module named pandas` usually just means an earlier `pip install` failed.

| What you see | Why | Fix |
|---|---|---|
| `Encountered error while generating package metadata` … `pandas` | pip found no ready-made pandas for your Python, so it tried to build one | Rebuild the toolbox with Python 3.13 (below) |
| `ModuleNotFoundError: No module named 'pandas'` | The install failed, or the toolbox is off | Check for `(venv)` in your prompt, then run the chapter's `python -m pip install` line again |
| `No module named 'mlflow'` (or another helper), but others work | You ran a Python that didn't get this chapter's install, often by typing `py` | Turn the toolbox on, use `python` instead of `py`, and run the chapter's install line again |
| `running scripts is disabled on this system` | Windows blocks the activate script | Run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`, answer `Y`, then activate again |
| `The token '&&' is not a valid statement separator` | Older PowerShell doesn't know `&&` | Run the two commands one at a time |
| `py` can't find 3.13 | Python 3.13 isn't installed | Redo Step 1, then reopen the terminal |
| `Python was not found; run without arguments to install from the Microsoft Store` | You typed `python3`, or the toolbox is off | Use `py -3.13`, or turn the toolbox on and use `python` |

**Rebuild the toolbox.** In the chapter's folder (for example `chapter-04-mlflow`), one line at a time:

```powershell
deactivate                          # an error here is fine: it means no toolbox was on
Remove-Item -Recurse -Force .\venv
py -3.13 -m venv venv
.\venv\Scripts\Activate.ps1
python ../chapter-01-setup/check_setup.py
```

In **Git Bash** (prompt ends in `$`), use `rm -rf venv` for the second line and
`source venv/Scripts/activate` for the fourth.

When it says `READY`, run the chapter's `python -m pip install` line again.

## Self-check

1. You changed the file, but the screen shows the old words. What did you forget?
2. What does `print` do?

<details><summary>Answers</summary>

1. To save the file. The computer runs the saved version.
2. It shows words on the screen.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "A program is..."

## What you just learned

- You installed the three core tools every developer uses: **Python**, **VS Code**, and
  **Git**.
- You found and used the **terminal**.
- You created a folder, wrote a Python file, and **ran** your first program.
- You learned that **variables** are labeled boxes and `print` shows things on screen.
- You learned that **errors are normal** and tell you what to fix.

## Your win

**You wrote a program, and it knows your name.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 02: Your First Tiny AI Experiment](../chapter-02-data/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
