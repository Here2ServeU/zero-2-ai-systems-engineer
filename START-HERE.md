# Start here

You do this once. It costs nothing. Go slowly. You can't break your computer with anything on this page.

## 1. Watch one video

It installs Git, Python and VS Code, one click at a time. Watch only the video for your computer.

| Your computer | Video | Length |
|---|---|---|
| **Mac** | [Install Git, Python and VS Code on a Mac](https://www.youtube.com/watch?v=8ZIiXg4XOY0) | about 16 min |
| **Windows** | [Install Git, Python and VS Code on Windows](https://www.youtube.com/watch?v=f091sbQSv7I) | about 28 min |

⚠️ **One change from the videos: install Python 3.13,** not the newest Python from the yellow button. Some packages don't
support the newest one yet. [Chapter 01, Step 1](chapter-01-setup/README.md#step-1--install-python) shows how.

More setup videos: [youtube.com/@BuildWithEmmanuelN](https://www.youtube.com/@BuildWithEmmanuelN).

## 2. The Terminal Bridge

**The terminal is how you talk to the computer by typing. The mouse points. The terminal speaks.**

*(Finished Linux for AI/ML Systems? Skip this part.)*

| Mac | Windows |
|---|---|
| Press **Cmd + Space**, type `Terminal`, press Enter | Press the **Windows** key, type `PowerShell`, press Enter |

Try each one, in this order. Before you press Enter, guess what it will say.

| What you want | Mac · Linux | Windows | You should see |
|---|---|---|---|
| Where am I? | `pwd` | `pwd` | The name of the folder you're in |
| What is here? | `ls` | `dir` | A list of folders and files |
| Walk into a folder | `cd Downloads` | `cd Downloads` | No message. The prompt now says `Downloads` |
| Walk back out | `cd ..` | `cd ..` | No message. `Downloads` is gone from the prompt |
| Stop! | **Ctrl + C** | **Ctrl + C** | A fresh, empty prompt |

**No message is good news.** Made a typo? Nothing broke. Type it again.

## 3. Get the course

"Clone" means "download a copy". Type one line at a time:

```bash
git clone https://github.com/Here2ServeU/zero-2-ai-systems-engineer
cd zero-2-ai-systems-engineer
```

**You should see** a few lines that end in `done.` Your prompt now says `zero-2-ai-systems-engineer`. That's **the course
folder**. Every chapter starts here.

## 4. Check your Python

| Mac · Linux | Windows |
|---|---|
| `python3.13 chapter-01-setup/check_setup.py` | `py -3.13 chapter-01-setup/check_setup.py` |

**You should see** `READY`. If it says `NOT READY`, it also says why.

**You're ready.** Go to **[Chapter 01: Set Up Your Computer and Say Hello](chapter-01-setup/README.md)**.

## Later, before Chapter 07

You don't need these yet.

### Docker

[Chapter 06, Step 1](chapter-06-docker/README.md) installs it.

### Windows: get make

Chapters 07 to 18 use `make`, a shortcut for longer commands. Macs have it. Windows doesn't. The Makefiles run `bash`, so
install `make` in one of these ways. Option 1 is the best one:

1. **WSL (Ubuntu)**: open PowerShell **as Administrator** and run:
   ```powershell
   wsl --install          # restart your computer when it finishes, then open "Ubuntu"
   ```
   then, inside the Ubuntu window:
   ```bash
   sudo apt update && sudo apt install -y make
   ```
2. **Git Bash**: install [Git for Windows](https://git-scm.com/download/win) (it includes Git Bash), then in PowerShell run
   **one** of these:
   ```powershell
   winget install ezwinports.make     # Windows Package Manager (built in to Windows 10/11)
   choco install make                 # if you use Chocolatey (run as Administrator)
   scoop install make                 # if you use Scoop
   ```
   Close and reopen **Git Bash**, and run every `make` command from Git Bash (not PowerShell or Command Prompt).

Check it worked: `make --version` should print a version number.

## Stuck?

| You see | What it means | Do this |
|---|---|---|
| `command not found: python3.13`, or `py` isn't found | Python 3.13 isn't installed, or this terminal is old | Open a new terminal. Still there? Do [Chapter 01, Step 1](chapter-01-setup/README.md#step-1--install-python) |
| `git` is not recognized | Git isn't installed, or this terminal is old | Open a new terminal. Still there? Go back to the video |
| `destination path ... already exists` | You already downloaded it | Skip the clone line, and run `cd zero-2-ai-systems-engineer` |
| `make` says there are no make commands here | You're in the top folder | Go into the chapter first: `cd chapter-10-kubernetes` |
| A red error on Windows when you install | Often the Python version | [Windows install help](chapter-01-setup/README.md#windows-install-help) |
