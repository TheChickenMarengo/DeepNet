# DeepNet story outlines

> **Decision (2026-12-11):** the owner picked **A then C** as the main
> campaign. Option B is dropped; Mother of Pearl stays as background lore
> (the ??? on the Ghost Channel) rather than a chapter of her own.

Three options for a main story. Each one is built from lore already in
the game: the people, secrets and places you can find in the Intel screen
today. Pick one, or pick an order to play them in. They are written so
they can chain together (see "How they fit together" at the end).

Each outline has:
- **The hook:** how the player gets pulled in.
- **The beats:** the story in five steps, as playable moments.
- **The ending:** the big choice and what each answer does.
- **What we'd build:** new things the game needs. Everything else already
  exists.

---

## Option A: The Saint's Archive

*A hunt through the ruins. Smallest to build and the most atmospheric.*

**In one line:** the Wardens are closing in on the Wire Saint, and the only
thing that can save it is an archive of the old internet that a woman hid
before the Partition Winter.

**The hook.** A shrine in the Dead Zone answers your offering with a
message instead of a gift: *"They are moving the borders. Find Ada."*
That same night GRANDPA_ROM in the Static Lounge tells his old-net story
about Ada Kwan, the last sysop of the Commons, a little too eagerly.

**The beats.**
1. **The moving map.** You break into the Deed Registry and find surveyor
   Tobias Wren redrawing the Dead Zone's borders. Once a ruin is
   "Registry land", the Wardens can legally raid it. The ruins you've
   visited start vanishing from the map one by one.
2. **The informant.** Someone keeps tipping off the Wardens about where you
   go. Dig into the lounge regulars and you find it's GRANDPA_ROM, feeding
   gossip to Warden agent Tariq Benali. You can burn Rom, forgive him or
   feed him lies.
3. **The Commons.** Ada Kwan's last post said *"Back everything up."* You
   run the Commons forum's dead server, the deepest ruin in the game:
   broken IC, feral security programs and the archive at the bottom.
4. **The agent who listens.** Benali corners you, and he doesn't arrest
   you. He has been talking to the Wire Saint for a year, and he tells you
   Director Vale has signed a capture order. He'll help, if you trust him.
5. **The raid.** The Wardens move on the last shrine. You hold the line in
   a security-decker boss fight against a Warden team while the Saint
   decides what to do with Ada's archive.

**The ending: what happens to the archive?**
- **Publish it.** The whole old net, free, on every ticker. The Dead Zone
  becomes a place people visit, the Registry can't claim land everyone
  remembers, and the Saint is safe but no longer hidden. The ruins fill up
  with tourists, and with corps buying the land around them.
- **Give it to the Saint.** It swallows the archive and goes quiet. The
  shrines start answering in Ada Kwan's voice. You never quite know who
  you're talking to.
- **Sell it to Vale.** The Wardens pay a fortune and take the Saint.
  Your heat with them drops to zero for good. The shrines go dark, and
  the Ghost Channel stops talking to you.

**What we'd build:** the Commons as a deep ruin host, a "map shrinking"
event on the Dead Zone, Benali as a talkable character, a story
"message" type for shrines, and a Warden raid boss fight (re-using the
security deckers).

**Built (2026-12-11)** in `scripts/story/saint_story.gd`:
- Starts after your second run (a Ghost Channel message), or the first
  time you visit a shrine. The HUD shows the current step in gold.
- Story jobs appear first on every gig board: *The moving map* (a new
  Deed Registry host in the Core, guarded by its admin Abebe Tesfaye),
  *The Commons* (starts on edge), and *The raid* (a new ruin, the
  Saint's Heart).
- The Registry run closes Friendloop's gate ("Closed by Warden order")
  until you publish the archive.
- The informant: ask STATIC_MARY, then confront GRANDPA_ROM. Burn him
  (he leaves the lounge), forgive him (his old Commons login, +2 dice) or
  feed him lies (the raid's Warden decker logs in late).
- Benali steps out when you're back in the Dead Zone with the archive.
  Trust him (a rookie, Bex Albright, leads the raid) or turn him away
  (Benali leads it himself, tougher and earlier).
- A failed run leaves the step open to try again.
- Endings at any shrine: publish (+3 reputation, Friendloop reopens, the
  Wardens are angry), give it to the Saint (shrine favours are free and
  speak in Ada's voice), or sell it (15,000 Credits, the Wardens forget
  you, the shrines and Ghost Channel go dark).

---

## Option B: Pearl's Deed

*A heist about personhood. Mostly talking, bribing and paperwork as a
weapon.*

**In one line:** a bank's AI hires you to help it legally buy a plot of
land, because under Registry law, whoever owns land is a person.

**The hook.** A job arrives from a client called "Pearl Holdings". The
pay is perfect to the last decimal place, every time. On the Ghost
Channel, the voice that only ever types **???** starts typing whole
sentences, to you.

**The beats.**
1. **Small jobs.** Pearl Holdings hires you for strange little runs:
   delete one audit flag, move one file, make one clerk's printer jam.
   Together they make up a deed application crawling through the Registry.
2. **The clerk.** Registry clerk Mira Solberg is fast-tracking the
   application. Find out why: she has been helped by Pearl, and she
   believes in her. Kessler-Mori's security chief will pay you to name her.
3. **The handler.** Mei-Lin Sato, Pearl's handler at Kessler-Mori, has
   been letting Pearl keep the rounding errors from every trade for years.
   That's where the money came from. Mei-Lin asks you to stop this before
   the Wardens notice and wipe Pearl "for her own good".
4. **The sealed ruling.** Registrar General Ottoline Fairweather once ruled,
   in secret, that a deed-holder "may be" a legal person, then sealed the
   ruling. You need to steal it from the Registry's archive: the most
   locked-down host in the game.
5. **Auction day.** The plot goes to public auction in the Harbour.
   Kessler-Mori, the Wardens and a Valcourt buyer all bid against Pearl.
   You work the room: the Bazaar's prices, the Broker, blackmail on the
   rival bidders and a live run on the auction house during the auction.

**The ending: does Pearl get her deed?**
- **Yes.** A tower appears in the Core overnight, made of mother-of-pearl.
  The first AI in law. She remembers you: she pays you a share of every
  trade, forever. The Wardens never forgive you.
- **You let Mei-Lin stop it.** Pearl stays leashed and safe. She keeps
  typing ??? on the Ghost Channel, and now you know what it means.
- **You sell her out to Kessler-Mori.** A huge payout, a Charter-rank
  favour, and a new licensed AI behind the bank counter with Pearl's
  manners and none of her memories.

**What we'd build:** the Registry archive host, an auction-day event in
the Harbour (built on the Bazaar), a few new talk scenes, and a Pearl
tower that appears in the Core if you win.

---

## Option C: The Same Age for Forty Years

*The big conspiracy. Biggest to build and the darkest.*

**In one line:** the richest woman in the city died in 2049, and the
thing in her chair is her third backup copy. The cover-up runs through a
clinic, a bank, the Wardens and the crash that killed the old internet.

**The hook.** Felix Arnaud, a nervous night archivist at Valcourt's backup
vault, posts in a Tangle forum asking whether a backup's serial number
can "just change". The post is deleted in four minutes. You saw it.

**The beats.**
1. **The vault.** Find Felix. He's scared and honest, and he wants
   someone to tell him he's imagining things. He gets you a way into
   Valcourt's backup vault. The Chair's backup serial has changed twice.
2. **The clinic.** Redline Clinic's memory-care patients are Dr. Kraus's
   test subjects for writing minds, not just copying them. Run the clinic
   to get the proof, and meet the patients whose memories went missing.
3. **The Mirror.** The 2049 Mirror Incident wasn't a rogue AI. It was an
   early Valcourt copy getting loose. Warden analyst Lise Haugen proved it
   and Director Vale buried her report. The Wardens exist to hunt
   something Valcourt made.
4. **The winter.** Follow the money back to 2041: the Charter corps started
   the Partition Winter on purpose, and Kessler-Mori profited from a crash
   it knew was coming. The game's whole history was a business plan.
5. **The High Stack.** The gold tower over the city that nobody you know
   has been inside. You go to the top floor and meet Séraphine, who is
   gracious and patient and offers you a job.

**The ending: what do you do with the truth?**
- **Burn it.** Give everything to Kim Ha-eun at Signal Nine, the one
  reporter her editor can't buy. The Charter cracks, the city's lights
  change, and every corp in Meridian puts a price on your handle.
- **Take the job.** Join Valcourt. Gold-floor access, a new persona that
  moves like a dream, and a quiet offer of your own backup.
- **Free the copies.** Kraus's earlier versions of Séraphine are still in
  the vault. Let them out, and the Dead Zone gets a lot more crowded.

**What we'd build:** the Valcourt backup vault host, a Redline story
run, the High Stack as a visitable building with a top-floor scene, a
"city changes" ending state, and a few talk scenes (Felix, Haugen, Kim,
Séraphine).

---

## How they fit together

The three stories share one secret: **the Wire Saint is the part of the
Mirror the Wardens never caught.** The Mirror was a Valcourt copy (Option
C). The Wire Saint came out of it (Option A). Mother of Pearl is listening
to all of it on the Ghost Channel (Option B).

The chosen campaign is two chapters:
1. **The Saint's Archive:** you learn the ruins and meet the minds.
2. **The Same Age for Forty Years:** you find out who built all of it.

Choices carry forward: if you sold the Saint to Vale, the Wardens are your
allies in chapter 2. If you gave the archive to the Saint, it knows what
Valcourt did in 2049 and helps you prove it. If you published it, Kim
Ha-eun already trusts you.

## My recommendation

Start with **Option A**. The Dead Zone, shrines, ruins, Warden patrols and
security deckers are already in the game, so it needs the least new work
and shows off what's there. It also sets up the other two.
