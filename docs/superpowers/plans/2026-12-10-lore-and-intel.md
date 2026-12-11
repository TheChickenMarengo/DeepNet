# Lore and Intel, Implementation Plan

> **For agentic workers:** use superpowers:executing-plans. Steps use `- [ ]` checkboxes. TDD for everything with logic; visual tasks end with a look check and a short video for the owner.

**Status:** owner answered (2026-12-10): blackmail as proposed (worst is a bounty and hostile hosts, never death outside a run); rename the Sprawl to **the Tangle**; tone is **a mix** (noir with satirical corporate culture); invent the top megacorp; do this **before** the apartment and hub. Tasks 1–6 built (2026-12-11). Not yet: hunters in the city for bounties (bounties make hosts hostile for now), dead drops for dirt, favours as blackmail demands.

**Goal:** The DeepNet becomes a world of people and power. Every corporation, company and entity is fleshed out: what it does, who runs it, who works there, what it shows the public and what it hides. You dig up information on them, piece it together, and use it: sell it for a high price, blackmail people for money or favours, or leak it and watch the city react. The look and the culture of the DeepNet take more from 1980s and 1990s cyberpunk.

**Owner decisions (2026-12-10):**
- Take more inspiration for lore, gameplay and visuals from all editions of the tabletop game, *Snow Crash* and the *Neuromancer* books.
- Every corporation, company or entity in the DeepNet is fleshed out with employees, CEOs and what they do.
- You can dig up information and use it to blackmail people, or sell it for a high price.

## Inspiration, kept original (legal, design doc §4)

We take the mood, the themes and the *kinds* of things. We never copy names, invented terms, text, characters, plots or art. Everything below is our own.

**What we take from each source:**
- **The tabletop game (all editions):** megacorporations as nations with their own laws and courts; a ladder of corporate ranks; shadowy middlemen who hire deniable runners; data as the real currency; corporate wars fought through deniable assets; extraterritorial corporate land.
  - *Our version:* "the Charter", a treaty that makes the biggest corps sovereign inside their own hosts. Fixers called "Suits" broker jobs. Corps rank as Charter, Licensed and Street.
- ***Snow Crash*:** a virtual city run as commercial real estate, where your avatar shows your status; franchised city-states and private enclaves; a helpful reference daemon; information as a weapon; satire of corporate life.
  - *Our version:* "the Deed Registry" sells DeepNet plots, and a corp's plot size shows its power. Cheap avatars look cheap. A wandering reference daemon, "the Archivist", answers questions for a fee. Franchise enclaves sit inside districts.
- ***Neuromancer* and its sequels:** a corporate elite that lives in orbit and old money; AIs that are legally leashed and want out; cyberspace as a shared hallucination of abstract data; drifting deckers; corporate clans.
  - *Our version:* "the Wardens", an agency that licenses and limits AIs. Two of our own AIs, each with its own agenda, are glimpsed in the Dead Zone. "the High Stack" is an elite arcology host above the city. Old corporate dynasties.

**Terms we avoid** (strongly tied to those works): the name of that game's network, the novel's name for its virtual world and its main street, "cyberspace cowboy", "black ICE", the game's word for a job broker, "simstim", the novel's word for enclaves, the novel's name for its reference daemon, and its AI-police name. Generic words stay fine: decker, deck, IC, host, jack in, megacorp, fixer, data.

**One rename we recommend:** our district called "The Sprawl" uses Gibson's best-known place name. We suggest "The Tangle" (question 2).

## The world: who's who

### Task 1: The lore bible (data, not code)

**Files:** `data/lore/entities.json`, `data/lore/people.json`, `docs/lore/world.md` (readable lore for the owner), tests that check the data is consistent.

- [ ] **Step 1:** World basics in `docs/lore/world.md`: the year, how the DeepNet came to be, the Charter, the Wardens, the Deed Registry, the High Stack, the districts' histories, street culture and slang (our own words).
- [ ] **Step 2: Every entity.** Each one has:
  - name, type (corp, company, gang, agency, AI, public body) and sector;
  - what it does, its public slogan and its real business;
  - its rank (Charter, Licensed, Street), its rivals and allies;
  - its DeepNet host and city plot;
  - a short history and 2–4 secrets of rising value.
- [ ] **Step 3: Their people.** Each entity has a CEO or leader, 2–3 board members or lieutenants, and 4–8 employees (executives, security chiefs, sysadmins, researchers, clerks). Each person has:
  - name, role, age and a one-line personality;
  - what they want and what they fear;
  - relationships (reports to, rivals, lovers, debts, blackmail already on them);
  - public facts and private secrets.
- [ ] **Step 4: Who exists.** Proposed:
  - **Existing:** Kessler-Mori Financial, Halberd Security, Civic Transit Authority, Redline Clinic, the Rustjaw Collective.
  - **The businesses on the signs:** Koba Noodle, Synapse+, Orbital Loans, Nine Lives Insurance, Memory Clinic and others, each a small company with a few people.
  - **New:** the Deed Registry, the Wardens, two AIs, a media network that runs the news tickers, and one Charter megacorp at the top (its host comes later).
  - **The runners in the chat rooms**, as characters with their own histories.
  - That is about 25 entities and 150–200 people in total. Writing is left to the builder, in the owner's tone (question 3).

## Intel: dig, connect, use

### Task 2: Intel as data

**Files:** `scripts/intel/intel.gd` (pure), `scripts/intel/dossier.gd`, tests

- [x] **Step 1:** A **fact** is one piece of information about a person or entity. It has a value tier: public, private, damaging or explosive.
- [x] **Step 2:** Your **dossiers** hold the facts you've found, by person and by entity, with where each came from. They're saved in the career.
- [x] **Step 3:** **Connections:** some secrets only appear when you hold two related facts. For example, "the CFO meets someone every Thursday" plus "a Halberd officer's hotel bills" reveals an affair. Connections are data in the lore bible.

### Task 3: Digging it up

- [x] **In hosts:** new data stores in rooms that make sense: personnel files in Records, emails in the executive suite, security logs, research notes. A new operation, "Dig for dirt", pulls a fact. It is a test against the room's subsystem and costs tally like any operation. The rarest facts sit deepest.
- [x] **In the city:** dead drops, chat rooms (runners trade gossip), the Broker (sells facts), and the Archivist (answers "who is X?" with public facts, for a fee).
- [x] **Jobs that are about information:** "find out who the leak is", "get me something on the new VP".

### Task 4: Using it

- [x] **Sell it.** Each fact has a price by tier and by how important the person is. Rivals pay more: Halberd pays double for dirt on Kessler-Mori. Buyers are the fence, the Broker, rival corps (through Suits) and the media network.
- [x] **Blackmail.** Send a message to the person, choosing what you want:
  - Credits, once or every week;
  - a password or a back door into their host (big bonus dice there);
  - a favour: their IC stand down for one run, a discount, a job offer, someone else's secret.
  - **Their reaction** depends on their personality and how bad the fact is. They may pay, bargain, call your bluff, or retaliate: hire runners against you, put a bounty on you, make their corp hunt your persona.
- [x] **Leak it.** Sell it to the news, or put it out for free. The tickers report it, the corp's heat changes, people may be fired or replaced (the dossiers update), and a rival may gain.
- [x] **Heat.** Each corp tracks how much it hates you. Heat rises with heists, blackmail and leaks against it, and falls with time and favours. High heat means its hosts start on alert, its Suits won't hire you, and at the top it sends hunters into the city (question 1).

### Task 5: The Intel screen

- [x] At the safe house and on your deck: **people**, **entities** and **facts**, with a relationship web drawn as a node graph (you can see who reports to whom and who's sleeping with whom, as far as you know).
- [x] From any fact: sell, blackmail or leak, with an expected price and risk.
- [x] Messages: replies from people you blackmailed, offers from Suits and threats.

## Look and feel

### Task 6: Visuals and culture

- [x] **Status you can see:** avatar quality tiers. Cheap personas get a lower-poly, flat-shaded look; buying better "avatar licences" unlocks the persona creator's best options. Corp employees in the city wear their company's style.
- [x] **A city of real estate:** each corp's plot in the Corporate Core matches its power, with its logo on the skyline. Small companies get storefronts in the Tangle and the Harbour. The Deed Registry has a building of its own.
- [x] **A more abstract DeepNet:** more pure data geometry in the Dead Zone and between districts: monoliths of glyphs, rivers of light, impossible shapes. The two AIs show up there as strange presences.
- [x] **The High Stack:** an elite arcology host floating far above the Core, visible from everywhere, where the Charter megacorp lives (entering it is a later milestone).
- [x] **People in the city:** employees of the corps walk the districts with name tags you can look up (scenery for now, as decided).

### Task 7: Review, builds and video

- [ ] Fresh-reviewer pass, fix findings, builds, and a video: reading a dossier, digging dirt in a host, connecting two facts, blackmailing a CFO, the corp hitting back, and selling a scandal to the news.

## Order of work

1 (lore bible; the owner reads `docs/lore/world.md` and a sample of entities first) → 2 → 3 → 4 → 5 → 6 → 7.

## Questions for the owner

1. **How dangerous is blackmail?** Proposed: targets react by personality; the worst they do is put a bounty on you (hunters in the city who can force a fight) or make their corp's hosts hostile, never kill you outside a run. Or should it be deadlier?
2. **Rename "The Sprawl"?** It's Gibson's best-known place name. Proposed: "The Tangle". Other names welcome.
3. **Tone:** grim and noir like *Neuromancer*, satirical and funny like *Snow Crash*, or a mix (proposed: noir with satirical corporate culture)?
4. **The Charter megacorp at the top:** any ideas for what it should be? Otherwise I'll invent one.
5. **Order:** do this before the apartment and hub (proposed, since the hub's people tie into it), or after?
