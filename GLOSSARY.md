# Glossary — every new word, in plain language

Keep this open in a second tab. When a chapter uses a **bold word** you don't know, find it
here. No definition assumes you already know another hard word.

## The basics

- **Program / script** — A list of instructions you hand to the computer, one line at a time.
  The computer does *exactly* what the list says, in order.
- **Code** — The words and symbols you write to make a program.
- **Python** — The language we write our programs in. It reads almost like English.
- **Run** — To make the computer actually *do* what your program says.
- **Terminal** (also "command line") — A text window where you type commands to the computer
  instead of clicking buttons.
- **Command** — One line you type into the terminal to tell the computer to do something.
- **Editor / VS Code** — The app where you write and save your code. VS Code is a popular,
  free one.
- **File** — A saved document. Code lives in files (Python files end in `.py`).
- **Folder / directory** — A box that holds files (and other folders).
- **Variable** — A labeled box that holds a value. `name = "Sam"` puts *Sam* in a box called
  `name`.
- **Print** — Tell the program to show a message on the screen.
- **Error** — The computer's way of saying "I didn't understand" or "something went wrong."
  Errors are normal. They tell you what to fix.
- **Install** — To add a new tool or helper onto your computer so you can use it.

## Keeping your work safe and shareable

- **Git** — A tool that saves snapshots of your project so you can go back in time and never
  lose work.
- **Commit** — One saved snapshot of your project at a moment in time.
- **GitHub** — A website that stores your project online so others (and other computers) can
  see it and work with it.
- **Push** — Send your saved snapshots up to GitHub.
- **Repository (repo)** — The whole project folder that Git is tracking.
- **Virtual environment (venv)** — A clean, private toolbox just for one project, so each
  project's tools don't bump into each other.

## Data and AI/ML

- **AI (Artificial Intelligence)** — Software that does things that usually need human smarts,
  like spotting patterns or writing text.
- **ML (Machine Learning)** — A kind of AI where the computer *learns from examples* instead
  of being told every rule.
- **Dataset** — A table of examples, like a spreadsheet with rows and columns.
- **Row** — One example in the table (like one payment).
- **Column / feature** — One kind of clue in the table (like the dollar amount).
- **Model** — A pattern-spotter that learns from examples and then makes guesses on new ones.
- **Train** — Let the model study the examples so it can guess well later.
- **Decision tree** — A simple model that works like a game of yes/no questions leading to a
  guess.
- **Fraud** — Fake or sneaky payments that should not be allowed. Our example system hunts
  for these.
- **Anomaly** — Something that doesn't fit the normal pattern; an oddity worth a closer look.
- **Train/test split** — Splitting your examples into two piles: most to study from, some kept
  hidden to quiz the model fairly.
- **Accuracy** — How often the model is right overall.
- **Precision** — When the model shouts "fraud!", how often it was actually right.
- **Recall** — Out of all the real fraud, how much the model caught.
- **MLflow** — A tool that automatically keeps a tidy notebook of every experiment you run.

## Serving and packaging

- **API** — A doorway that lets one program ask another program for something over the
  internet. ("Application Programming Interface.")
- **Endpoint** — One specific door of an API, like `/predict` or `/health`.
- **Flask** — A small Python helper for building a web service (a "front desk") others can
  talk to.
- **Request** — A message sent *to* a program asking it to do something.
- **Response** — The answer the program sends back.
- **JSON** — A simple, tidy text format for sending data between programs.
- **curl** — A command-line tool that lets you knock on an API's door from the terminal.
- **Port** — A numbered "window" on a computer that programs use to talk. Our examples use
  window `5000`.
- **Docker** — A tool that packs your program and everything it needs into a "lunchbox"
  (a *container*) so it runs the same on every computer.
- **Image** — The recipe/snapshot Docker builds. A running copy of an image is a *container*.
- **Container** — A running, packed-up copy of your program. The "lunchbox," opened and in use.
- **Dockerfile** — The recipe that tells Docker how to build the image.

## Cloud and DevOps

- **Cloud** — Renting someone else's computers over the internet instead of buying your own.
- **AWS** — Amazon's cloud, one place to rent computers and storage.
- **EC2** — A single rented computer in AWS.
- **Terraform** — A "robot builder." You write a wish-list of the cloud computers you want,
  and it builds them for you.
- **Infrastructure as code** — Writing down the computers/servers you want in a file, instead
  of clicking buttons by hand.
- **Free tier** — A small amount of cloud use that's free for new accounts. Stay inside it to
  avoid charges.
- **CI/CD** — A robot helper that automatically checks and ships your code every time you
  change it. (Continuous Integration / Continuous Delivery.)
- **GitHub Actions** — GitHub's built-in robot helper for CI/CD.
- **Kubernetes (k8s)** — A traffic controller that runs and manages *many* copies of your
  container, restarting any that fall over.
- **Deployment** — Putting your program where real people can use it.
- **Canary release** — Showing a new version to a tiny slice of users first, to catch problems
  before everyone sees them.
- **Blue/green** — Keeping two copies (old and new) and switching traffic over instantly, so
  you can switch back fast if needed.
- **Feature flag** — An on/off switch in your code for turning features on or off without
  rebuilding.

## Watching and healing

- **Monitoring / observability** — Watching your running program's health so you notice
  problems early.
- **Metric** — A number you track over time, like "requests per minute" or "errors."
- **Prometheus** — A tool that collects and stores metrics.
- **Grafana** — A tool that turns metrics into pretty, watchable dashboards (charts).
- **Dashboard** — A screen of charts showing how your system is doing right now.
- **AIOps** — Using AI to help run systems: spotting problems and even fixing them
  automatically.
- **Drift** — When the real world slowly changes so your model's old training no longer fits.
- **Retraining** — Teaching the model again on fresh data when drift shows up.

## Modern AI: smart writing robots

- **LLM (Large Language Model)** — A "super-smart pen pal": software that reads and writes text
  and can answer questions. Claude, GPT, and Gemini are examples.
- **Prompt** — The question or instructions you send to an LLM.
- **System prompt** — A standing instruction the LLM always follows (like "you are a polite
  bank helper").
- **Token** — A small piece of a word. LLMs measure their work in tokens.
- **API key** — A secret password that lets your program use a paid online service. Never put
  it directly in your code; keep it in your computer's settings.
- **RAG (Retrieval-Augmented Generation)** — Giving the LLM your *own* notes to read before it
  answers, so it answers from your facts instead of guessing.
- **Embedding** — Turning a piece of text into numbers so the computer can find similar text.
- **Vector database / ChromaDB** — A special store that holds those number-versions of text and
  finds the closest matches fast.

## The foundation track (Chapters 07–09)

- **The four stages** — Every chapter from 07 on: build it locally, make it cloud-ready, ship it,
  harden it. See the [course map](COURSE_MAP.md).
- **Provider (Terraform)** — A plugin that lets Terraform talk to one platform: Docker, AWS,
  Azure, or Google Cloud.
- **Resource / data source** — A thing Terraform builds / a thing Terraform only looks up.
- **Module** — A reusable Terraform blueprint, like a standard floor plan used in many buildings.
- **State** — Terraform's notebook of what it has built. Kept in an S3 bucket from Stage 3 on.
- **State locking** — Only one person (or robot) can change things at a time; others wait.
- **Plan / apply / destroy** — Preview the changes / make them / delete everything.
- **OpenTofu** — The open-source twin of Terraform. Same files, `tofu` instead of `terraform`.
- **Mock provider** — A pretend cloud used by `terraform test`, so tests run free and offline.
- **LocalStack** — A pretend AWS that runs in Docker, for practice.
- **Checkov / tflint** — Checkers that read Terraform for security mistakes / typos and bad habits.
- **IAM role** — A badge a server or robot wears that says what it may do. No password, no keys.
- **IMDSv2** — The safer way a server asks AWS "who am I?". Blocks a common credential-theft trick.
- **SSM Session Manager** — Opens a shell on an AWS server without SSH, open ports, or key files.
- **`aws login`** — Logs the AWS CLI in with your console sign-in and gives it credentials that
  expire on their own.
- **VPC** — Your own private network inside a cloud.
- **Subnet (public / private)** — A slice of the VPC in one data center. Public ones have a road
  to the internet; private ones don't.
- **Availability Zone (AZ)** — A separate data center inside a region. Spread across AZs so one
  fire doesn't close the bank.
- **CIDR** — A way to write an address range, like `10.80.0.0/16`.
- **Application Load Balancer (ALB)** — The front door that shares visitors across healthy servers.
- **Health check** — The front door calling `/health` to decide which servers get visitors.
- **Launch template** — The recipe for one new server.
- **Auto Scaling group (ASG)** — Keeps the right number of healthy servers running, replacing sick
  ones and adding more when busy.
- **Security group reference** — A firewall rule that says "allow *that group*" instead of
  "allow *these addresses*".
- **Chaos test** — Breaking something on purpose to prove users don't notice.
- **Pull request (PR)** — "Please review and merge my change."
- **Lint** — An automatic check for bugs, bad patterns, and style.
- **Coverage** — How much of the code the tests actually run.
- **gunicorn** — A production web server for Python apps.
- **OIDC (for CI)** — The robot proves "I am this repo's workflow" and the cloud hands back
  credentials that expire within an hour. No stored keys.
- **Immutable tag** — An image label that can never be moved to different contents.
- **SBOM** — Software bill of materials: the full ingredient list of an image.
- **Image signing (cosign)** — A tamper-proof stamp saying who built an image.
- **Provenance** — A signed record of how, where, and from which commit something was built.
- **Pinned action (SHA)** — Using an exact commit of a GitHub Action, so nobody can swap its code.
- **Branch protection** — Rules that stop anyone changing `main` without green checks.
- **Environment (GitHub)** — A named deploy target that can require approval and only run from `main`.
- **Dependabot** — A GitHub robot that opens pull requests to update dependencies.
- **CodeQL** — GitHub's code scanner for security bugs.
- **ADR (Architecture Decision Record)** — A short note: the choice, the options, and why.
- **Runbook** — Step-by-step instructions for when an alarm fires.

## The platform chapters (Chapters 10–18, four stages)

- **kind** — "Kubernetes in Docker": a free practice cluster on your laptop.
- **Probes (startup / readiness / liveness)** — "finished starting?", "ready for visitors?",
  "still alive?". Readiness decides who gets traffic; liveness decides who gets replaced.
- **Topology spread** — Rules that spread copies across zones and nodes.
- **AKS / GKE Autopilot** — Microsoft's and Google's managed Kubernetes. In Autopilot, Google runs
  the nodes and you pay per pod.
- **Admission policy (Kyverno)** — A guard at the cluster's door that checks every new pod, for
  example "only signed images".
- **Golden signals** — Traffic, errors, latency, saturation: the four numbers every service reports.
- **Histogram** — A metric that sorts values (like response times) into buckets, so you can ask
  "how many were under 300 ms?".
- **SLI / SLO / error budget** — The measurement / the promise / the share you're allowed to miss.
- **Burn rate** — How fast the error budget is being used. 1× = exactly on budget for the month.
- **Multi-window alert** — An alarm that needs a long AND a short window to be bad, so it fires fast
  and clears fast.
- **promtool** — Prometheus's tool for checking and unit-testing alert rules.
- **Trace / span / OpenTelemetry** — One request's story / one step in it / the open standard for both.
- **Cardinality** — How many different label combinations a metric has; too many crashes Prometheus.
- **AIOps** — Using data and models to spot and fix operational problems.
- **z-score** — How many standard deviations a reading is from normal.
- **Guardrail / kill switch** — A rule that limits what automation may do / one action that stops it.
- **Audit trail** — A record of what was done, by whom (or what), and why.
- **PSI (Population Stability Index)** — One number for how much a feature's values moved since
  training: under 0.1 stable, 0.1–0.2 worth a look, 0.2+ drifted.
- **Champion / challenger** — The model serving today / a new one trying to replace it, both scored
  on the same new rows.
- **Promotion gate** — One check a model must pass before it serves customers.
- **Model alias** — A movable label on a model version in the registry (`champion`, `candidate`,
  `previous`); promotion and rollback move the label.
- **Lineage** — The record of which data and which code produced a model.
- **skops** — A safe way to save scikit-learn models: unlike pickle, loading it can't run hidden code.
- **Progressive delivery** — Releasing in small checked steps (canary) instead of all at once.
- **Argo Rollouts / Rollout** — A Kubernetes controller for canary and blue/green releases / its
  replacement for a Deployment that releases in steps and can abort.
- **Analysis (inconclusive)** — An automatic check of the canary's numbers; "inconclusive" means
  too little data, so the release pauses instead of guessing.
- **Dashboards as code** — Dashboards written as files in Git and loaded by Grafana, not clicked.
- **Grafana sidecar** — A helper container that loads every ConfigMap with a given label as a dashboard.
- **Unit cost** — What one unit of business work costs (e.g. 1,000 fraud checks).
- **OpenCost** — Open-source tool that prices each pod from the real node prices.
- **LLM gateway** — One small service every app calls for AI answers. It holds the keys, retries,
  counts tokens and cost, and can switch providers without the apps changing.
- **Provider adapter** — The piece of the gateway that speaks one company's API (or the fake one).
- **Token** — A word-piece. Models read and write tokens, and you pay per token in and out.
- **Retry with backoff and jitter** — Try again after a wait that grows each time, plus a little
  randomness so many clients don't retry at the same moment.
- **RAG (retrieval-augmented generation)** — Find the right passages first, then ask the model to
  answer only from them, with sources.
- **Chunk** — A small piece of a document, sized so the search can find exactly the right part.
- **Embedding** — A list of numbers that stands for a piece of text; similar meaning, nearby numbers.
- **Cosine similarity** — A score from 0 to 1 for how close two embeddings point.
- **hit@3** — Share of test questions whose right document is in the top 3 results.
- **Refusal** — The assistant saying "I don't know from my sources" when nothing scored high enough,
  instead of guessing.
- **Eval gate** — A test set of questions that must score above a bar before a change ships.
- **Front door** — The one public entrance to the assistant: checks the key, the limits and the
  text before anything reaches a model.
- **API key hash** — Storing only a fingerprint (SHA-256) of each key, so a leaked list can't be used.
- **Rate limit / token budget** — Most requests per minute / most tokens per day, per user.
- **PII redaction** — Masking personal data (card numbers, emails, phone numbers) before it is sent
  or logged.
- **Prompt injection** — Text that tries to make the model ignore its rules ("ignore previous
  instructions…"). The front door blocks the common forms.
- **Fail closed** — When a safety check can't run (say, its store is down), refuse instead of
  letting traffic through unchecked.
- **Valkey** — An open-source, Redis-compatible in-memory store; here it keeps counters and the cache.
- **Readiness review** — A checklist signed before go-live: SLOs, alerts, runbook, cost, security.

## The cloud track (Chapters 10–18)

- **EKS (Elastic Kubernetes Service)** — Kubernetes that AWS runs for you. Same `kubectl`
  commands as on your laptop.
- **ECR (Elastic Container Registry)** — Your private shelf for images in AWS. EKS pulls images
  from here.
- **Helm** — Kubernetes' package manager. Installs, upgrades and rolls back apps with one command.
- **Chart** — A Helm package: a folder of YAML **templates** with blanks to fill in.
- **Values file** — The answers that fill in a chart's blanks. Same chart + different values =
  a different app or environment.
- **Release / revision** — One installed copy of a chart, and each numbered upgrade of it. You
  can `helm rollback` to any revision.
- **`helm test`** — Runs a small check pod inside the cluster, like `curl /health` from inside.
- **port-forward** — A tunnel from a door on your laptop to a Service in a cluster:
  `kubectl port-forward service/<name> 8080:80`. Works on every cluster.
- **LoadBalancer Service / NLB** — A Service that asks AWS for a real Network Load Balancer with
  a public address.
- **Ingress / ALB** — The public entrance for web traffic; on EKS it becomes an Application Load
  Balancer, which can also split traffic by weight (canary).
- **HPA (HorizontalPodAutoscaler)** — Adds copies when they're busy, removes them when quiet.
- **PDB (PodDisruptionBudget)** — "Never take down more than this many copies at once" during
  upgrades and maintenance.
- **NetworkPolicy** — A firewall rule for pods: who may talk to whom.
- **Cluster Autoscaler** — Adds or removes whole servers (nodes) when pods don't fit.
- **Spot instances** — Spare AWS servers at a big discount that AWS may take back with 2
  minutes' notice. Good for dev.
- **NAT gateway** — Lets servers in private subnets reach the internet without being reachable
  from it.
- **ServiceMonitor** — Tells Prometheus which Service to collect metrics from.
- **PrometheusRule** — Alert rules Prometheus checks continuously.
- **Job / CronJob** — Run a task to the end once / on a timetable.
- **Init container** — A container that runs to completion before the app starts in the same pod.
- **RBAC** — Kubernetes permissions: a Role lists what's allowed, a RoleBinding gives it out.
- **EKS Pod Identity** — Gives one pod's service account AWS permissions, with no access keys.
- **AWS Secrets Manager** — AWS's vault for secrets like API keys.
- **External Secrets Operator** — Copies secrets from the vault into Kubernetes Secrets and keeps
  them up to date.
