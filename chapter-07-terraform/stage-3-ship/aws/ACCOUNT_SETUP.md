# Set up AWS safely (do this once, before Stage 3)

**Labels:** Needs an account that may cost money · Easier with a helper the first time

Plan for 45–60 minutes*. You do this once; Chapters 08–18 reuse it.

What you will have at the end:

1. An AWS account whose all-powerful **root user** is locked away behind MFA.
2. **Budgets** that email you before you spend money.
3. An everyday **IAM user** (also behind MFA) that you use for all your work.
4. The AWS CLI on your laptop, logged in with **short-lived credentials** (no secret keys saved
   on your laptop).

> **Under 18?** You must be 18 or older to own an AWS account. A parent or guardian creates the
> account and enters the card details, and should sit with you for Parts A–C.

> **On the AWS Free plan?** Do **not** turn on *AWS Organizations*, *Control Tower*, or
> *IAM Identity Center*. Any of them switches your account to the Paid plan and ends your free
> credits. This guide never needs them.

The AWS website changes its look from time to time. If a button has moved, look for the same
words nearby, or type the service name into the search bar at the top of the console.

---

## Part A: Create the account

1. Go to **https://aws.amazon.com** and click **Create an AWS account**.
2. **Root user email address**: an email you can check now. **AWS account name**:
   `zero2ai-learning`. Click **Verify email address**, then type the code from your inbox.
3. Create a **root user password**: long (12+ characters) and used nowhere else. Save it in a
   password manager.
4. **Choose a plan**: pick the **Free plan**. It doesn't charge your card; it uses your free
   credits and blocks some expensive services. It also only launches *Free Tier* server sizes;
   the course's scripts pick those for you (Chapter 10 checks this before it builds anything).
5. **Contact information**: choose **Personal**, fill in the owner's details, accept the
   agreement.
6. **Billing information**: enter the card. Your bank may ask you to approve a small check charge.
7. **Confirm your identity** by text message or voice call.
8. **Support plan**: **Basic support – Free**. Click **Complete sign up**.

**You should see:** a page saying your account is being set up. It can take a few minutes, or up
to 24 hours, before you get the "Welcome" email.

## Part B: Lock the root user with MFA

1. Sign in at **https://console.aws.amazon.com** as **Root user**.
2. Top-right: click your account name → **Security credentials**.
3. **Multi-factor authentication (MFA)** → **Assign MFA device** → name `root-phone` →
   **Authenticator app** → **Next**.
4. **Show QR code**, scan it with Google Authenticator, Microsoft Authenticator, or Authy.
5. Type the current 6-digit code in **MFA code 1**, wait for it to change, type the new one in
   **MFA code 2**. Click **Add MFA**.

From now on the root user is only for account and billing settings. You will **never** create
access keys for it.

## Part C: Budgets so you never get a surprise bill

1. Search **Budgets** → **Create budget** → **Use a template (simplified)** →
   **Zero spend budget** → your email → **Create budget**.
2. **Create budget** again → **Monthly cost budget** → name `monthly-5-dollars` → amount `5.00`
   → your email → **Create budget**.
3. Search **Billing** → **Billing preferences** → **Alert preferences** → **Edit** → tick
   **Receive AWS Free Tier alerts** → **Update**.

> Budgets **warn** you. They don't stop spending. `make down` is what stops spending.

## Part D: Your everyday IAM user

You will do all your work as this user, never as root.

1. Search **IAM** → **Users** → **Create user**.
2. **User name**: `zero2ai-admin`. Tick **Provide user access to the AWS Management Console**.
   Choose **I want to create an IAM user**, set a **custom password**, and untick
   *Users must create a new password at next sign-in*. **Next**.
3. **Attach policies directly**. Tick `AdministratorAccess`. This is your own learning account;
   [ADR 0004](../../docs/adr/0004-human-access-short-lived-credentials.md) explains why, and what
   a company does instead. (A user with narrower permissions also needs
   `SignInLocalDevelopmentAccess` so the CLI can use the console sign-in.)
4. **Next** → **Create user**. On the next page, copy the **Console sign-in URL** (it has your
   account number in it) into your password manager.
5. Open the user → **Security credentials** → **Assign MFA device** (same steps as Part B,
   name it `admin-phone`).
6. Sign out. Sign in again with the **Console sign-in URL**, as `zero2ai-admin`, with your MFA code.

**You should see:** your user name `zero2ai-admin @ <account number>` in the top-right corner.

> There is no **Create access key** step. Secret keys saved on a laptop are the most common way
> AWS accounts get stolen. The next part logs you in with credentials that expire on their own.

## Part E: Install the AWS CLI and log in with short-lived credentials

### E1. Install (version 2.32 or newer)

- **Mac:** download and open **https://awscli.amazonaws.com/AWSCLIV2.pkg**.
- **Windows:** download and open **https://awscli.amazonaws.com/AWSCLIV2.msi**, then open a new
  terminal.
- **Linux / WSL:** follow **https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html**.

```bash
aws --version
```

**You should see:** `aws-cli/2.32.0` or a higher number. Older? Install again to upgrade.

### E2. Log in

```bash
aws login --profile zero2ai
```

Your browser opens. Choose your `zero2ai-admin` session (or sign in with your password and MFA
code), then approve. When asked for a region, type `us-east-1`.

### E3. Let Terraform use the same login

Terraform reads credentials through a small bridge. Add these lines to the file `~/.aws/config`
(on Windows: `%USERPROFILE%\.aws\config`), under what `aws login` already wrote:

```ini
[profile zero2ai-tf]
credential_process = aws configure export-credentials --profile zero2ai --format process
region = us-east-1
```

Then tell every tool in this terminal to use it:

```bash
export AWS_PROFILE=zero2ai-tf          # Windows PowerShell: $env:AWS_PROFILE="zero2ai-tf"
aws sts get-caller-identity
```

**You should see** your account number and an `Arn` ending in `user/zero2ai-admin`.

Credentials refresh by themselves for up to 12 hours. After that, run `aws login --profile zero2ai`
again.

### Stuck?

| You see | Fix |
|---|---|
| `aws: error: argument command: Invalid choice ... login` | Your CLI is older than 2.32. Reinstall from E1. |
| `AccessDenied ... signin:` when running `aws login` | The user can't use console sign-in for the CLI. Check `AdministratorAccess` (or `SignInLocalDevelopmentAccess`) is attached in IAM → Users → zero2ai-admin → Permissions. |
| `Unable to locate credentials` in Terraform | You opened a new terminal. Run `export AWS_PROFILE=zero2ai-tf` again. |
| Account "not yet activated" | New accounts can take up to 24 hours. Wait for the Welcome email. |

Now go back to the [Chapter 07 README](../../README.md#stage-3--ship-it) and continue Stage 3.
