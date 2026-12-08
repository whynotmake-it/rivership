import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

// The conversation in the Assistant showcase. Every reply is different and
// some run several screens, so pinning, following and streaming markdown
// all have something to show.

/// A step the assistant shows while it thinks.
@immutable
class AssistantStep {
  const AssistantStep(this.title, this.detail);

  final String title;
  final String detail;
}

/// A finished exchange from earlier in the chat.
@immutable
class AssistantTurn {
  const AssistantTurn({
    required this.prompt,
    required this.reply,
    required this.time,
  });

  final String prompt;
  final String reply;
  final String time;
}

/// A prompt to try, above the composer.
@immutable
class AssistantSuggestion {
  const AssistantSuggestion({
    required this.id,
    required this.label,
    required this.icon,
    required this.prompt,
    required this.reply,
    required this.steps,
  });

  final String id;
  final String label;
  final IconData icon;
  final String prompt;
  final String reply;
  final List<AssistantStep> steps;
}

/// Earlier today.
const assistantHistory = [
  AssistantTurn(
    time: '10:31',
    prompt: '''
We just brought home a tiny grey kitten and can't settle on a name. Any ideas?
''',
    reply: '''
- **Pebble**: small, smooth, and easy to call out.
- **Miso**: warm and playful for a soft grey coat.
- **Slate**: crisp and calm, especially with green eyes.
- **Cinder**: a gentle nod to charcoal fur and bright sparks.
- **Moth**: light on her feet and drawn to lamps.

Try calling a couple out loud for a day; the one that feels natural usually sticks.
''',
  ),
  AssistantTurn(
    time: '10:36',
    prompt: '''
She keeps climbing the living room curtains. Is that normal for a kitten?
''',
    reply: '''
Completely normal. Kittens are built to climb, and tall curtains offer the grip and height they look for when they feel a burst of energy or want a safe perch to watch the room.

Try placing a sturdy scratching post or cat tree right next to the window she favors, and gently move her there whenever you catch her on the fabric. **Redirecting without scolding** works much faster than saying no, and swapping in shorter blinds or tucking the hem up for a few months can save the curtains while she outgrows the habit.
''',
  ),
];

/// The prompts above the composer: a reply several screens long, a medium
/// one, and a prompt taller than a phone screen.
const assistantSuggestions = [
  AssistantSuggestion(
    id: 'trip',
    label: 'Three days in Lisbon',
    icon: LucideIcons.mapPin,
    prompt: '''
Plan three days in Lisbon for me. I want to walk most places, eat well, and see the best viewpoints, and I am happy to skip museums.
''',
    reply: '''
Lisbon rewards wandering without a schedule of ticketed sights. The hills frame every turn, and the best meals are casual stops between viewpoints. This three-day plan groups stops by neighborhood so you climb each hill once rather than three times.

## Day 1: Baixa, Alfama, and the eastern hills

- **Morning:** Start in **Baixa** with espresso and a warm pastel de nata at **Manteigaria**, then walk east into **Alfama** before the tour groups arrive. Follow the tiled alleys past **Sé de Lisboa** up to **Miradouro de Santa Luzia**, where the pergola and tile wall frame the river. Two minutes higher, **Miradouro das Portas do Sol** opens onto a wider terrace over the rooftops.
- **Midday:** Wind down through **Alfama** for an early lunch at **Taberna Sal Grosso** if you booked ahead, or walk to **Baixa** for a quick pork sandwich at **As Bifanas do Afonso**. A bifana with mustard and a small beer costs a few euros and keeps you moving.
- **Afternoon:** Climb into **Graça**, a calmer residential hilltop. Pause at **Miradouro da Graça** under the pine trees for a cold drink from the kiosk. Ten minutes higher sits **Miradouro da Senhora do Monte**, the highest viewpoint in central Lisbon, looking straight across **São Jorge Castle** to the **25 de Abril Bridge**.
- **Evening:** Walk down through **Mouraria** as the light softens. For dinner, head up to **Cervejaria Ramiro** for garlic shrimp, clams, and a prego steak sandwich, or book **Prado** in **Baixa** for seasonal Portuguese plates and natural wine.

## Day 2: Chiado, Bairro Alto, and Príncipe Real

- **Morning:** Begin at **Praça Luís de Camões** in **Chiado** with coffee and a pastry from **Fábrica Coffee Roasters**. Walk along **Rua Garrett**, duck briefly into **Livraria Bertrand**, the oldest operating bookstore in the world, then climb to **Miradouro de São Pedro de Alcântara** for views across the valley toward **Alfama** and the castle.
- **Midday:** Continue north into **Príncipe Real**. Stroll under the giant cedar in **Jardim do Príncipe Real**, then eat lunch at **A Cevicheria** (arrive near 11:45 to beat the line) or walk ten minutes west to **Mercado de Campo de Ourique**, a neighborhood food hall with grilled fish, petiscos, and lighter crowds than **Time Out Market**.
- **Afternoon:** Wander south through the quiet streets of **Lapa** and **Santos**, pausing on a bench in **Jardim da Estrela**. Cut back toward **Miradouro de Santa Catarina**, where locals sit on the low wall watching cargo ships pass beneath the bridge.
- **Evening:** Have a glass of vinho verde in **Bairro Alto** before nightlife starts. For dinner, put your name on the chalkboard at **Taberna da Rua das Flores** in **Chiado** right at 6:00 p.m.; the daily menu leans on fresh Atlantic fish, pork, and simple vegetables.

## Day 3: Cacilhas across the river, then Alcântara

- **Morning:** Walk to **Cais do Sodré** and take the ten-minute ferry across the Tagus to **Cacilhas**. Lisbon's skyline from the water is one of the finest views you will get. From the pier, walk along **Rua do Ginjal** to **Elevador Panorâmico da Boca do Vento**, a free cliffside lift up to **Almada Velha** with a wide panorama back over the city.
- **Midday:** Ride back down for lunch at **Ponto Final**, where yellow tables line the pier itself. Book a few days ahead, order the monkfish rice or grilled sea bass, and linger. If it is full, **Atira-te ao Rio** next door shares the same waterfront breeze.
- **Afternoon:** Take the ferry back to **Cais do Sodré** and walk forty minutes along the flat riverfront to **Alcântara** (or ride tram 15E). Wander **LX Factory**, a converted textile mill full of small shops and bookshops, and stop at **Landeau Chocolate** for a slice of chocolate cake and coffee.
- **Evening:** Wrap up in **Cais do Sodré** at **Taberna Tosca** for warm small plates and Portuguese reds, then take a slow evening walk along the river to **Praça do Comércio**.

### Rough daily budget

| Category | Rough cost per person | Notes |
| --- | --- | --- |
| Coffee, pastries, and snacks | 10 to 15 EUR | Espresso, two pastéis de nata, kiosk drink |
| Lunch and dinner | 45 to 65 EUR | Casual lunch plus sit-down dinner with wine |
| Transit and ferry | 6 to 10 EUR | Navegante card, ferry to Cacilhas, one tram |
| **Daily total** | **61 to 90 EUR** | Excludes lodging |

### Getting around

Most of this plan is on foot, and the center is compact enough that walking is often faster than waiting for a crowded streetcar. Buy a rechargeable **Navegante** card at any metro station (0.50 EUR for the card) and load it using the **zapping** option so the same balance covers the metro, buses, trams, and the **Cacilhas** ferry at slightly lower fares. Skip the long queue for Tram 28 unless you catch it before 8:00 a.m.; the route follows the exact Alfama and Graça streets you are already walking.

### Before you go

1. **Pack grippy shoes.** Lisbon's white limestone cobblestones (calçada portuguesa) turn surprisingly slick after light rain or morning dew, especially on steep downhill stretches.
2. **Book key dinners three to five days ahead.** Popular spots like **Ponto Final**, **Taberna Sal Grosso**, and **Prado** fill quickly, while walk-in places like **Taberna da Rua das Flores** work best right at opening.
3. **Carry a light layer in the evening.** Even on warm afternoons, the breeze off the Atlantic and the Tagus cools the hilltops right after sunset.
4. **Watch the cover charge (couvert).** Bread, olives, and cheese placed on your table are not free, usually 2 to 5 EUR per item; simply ask the server to take them away if you do not want them.
''',
    steps: [
      AssistantStep(
        'Grouping stops by neighborhood',
        'Alfama and Graça, Chiado and Príncipe Real, then across the river.',
      ),
      AssistantStep(
        'Checking viewpoints and opening hours',
        'Miradouros, ferries and restaurants that need a booking.',
      ),
      AssistantStep(
        'Estimating a daily budget',
        'Food, transit and the ferry, without lodging.',
      ),
    ],
  ),
  AssistantSuggestion(
    id: 'bread',
    label: 'Fix flat sourdough loaves',
    icon: LucideIcons.wheat,
    prompt: '''
Why does my sourdough keep coming out flat and dense?
''',
    reply: '''
A flat, dense sourdough loaf almost always means the dough lacked enough trapped gas or enough gluten strength to hold its shape in the oven.

1. **Under-fermented bulk rise.** If your kitchen is cool or your starter is sluggish, four hours on the counter may not be enough, leaving you with a gummy crumb and big tunnels near the crust. Let the dough rise until it grows by 50 to 75 percent, looks domed at the edges, and wobbles gently when you shake the bowl, rather than watching the clock.
2. **Over-fermented dough.** Pushing bulk fermentation too far breaks down the gluten network so the dough spreads into a pancake the moment you turn it out. If it smells sharply sour, feels sticky and slack, and leaves a wide pool on the bench, cut your bulk time by 45 to 60 minutes next bake or move the dough into a cooler spot.
3. **A weak or unfed starter.** A starter that takes more than six hours to double at room temperature does not have the yeast strength to lift a loaf. Feed it a 1:2:2 ratio (starter, flour, water) for two consecutive refreshings at around 24°C, and mix your dough right as it peaks.
4. **Too little surface tension during shaping.** Even well-fermented dough will spread sideways if the outer skin is loose. Use gentle coil folds during the first two hours of bulk fermentation, then pull the shaped round firmly against an unfloured patch of counter until the top feels taut.

> Bake in a preheated Dutch oven at 245°C with the lid on for the first 20 minutes; trapped steam keeps the crust soft long enough for the loaf to spring upward.

Change one variable on your next loaf, starting with the bulk rise, and you will see the difference right away.
''',
    steps: [
      AssistantStep(
        'Listing what flattens a loaf',
        'Fermentation, starter strength and shaping.',
      ),
      AssistantStep(
        'Matching each cause to a fix',
        'One change per bake, starting with the bulk rise.',
      ),
    ],
  ),
  AssistantSuggestion(
    id: 'code',
    label: 'Review a slow JS function',
    icon: LucideIcons.fileCode2,
    prompt: '''
Can you review this? It's slow on big lists.
```js
function getUniqueSortedUsers(users) {
  const result = [];

  for (let i = 0; i < users.length; i++) {
    const candidate = users[i];
    if (!candidate || !candidate.email) {
      continue;
    }

    let alreadyExists = false;
    for (let j = 0; j < result.length; j++) {
      const existingEmail = result[j].email.trim().toLowerCase();
      const candidateEmail = candidate.email.trim().toLowerCase();
      if (existingEmail === candidateEmail) {
        alreadyExists = true;
        break;
      }
    }

    if (!alreadyExists) {
      result.push(candidate);
      result.sort((a, b) => {
        const emailA = a.email.trim().toLowerCase();
        const emailB = b.email.trim().toLowerCase();
        if (emailA < emailB) return -1;
        if (emailA > emailB) return 1;
        return 0;
      });
    }
  }

  return result;
}
```
''',
    reply: '''
Three things in `getUniqueSortedUsers` compound quickly once `users` reaches a few thousand entries. On a list of 10,000 unique users, this does tens of millions of comparisons and string allocations, which is enough to freeze the page for several seconds:

- **Sorting inside the loop:** Calling `result.sort(...)` after every insertion re-sorts the growing array up to `n` times. You only need to sort once after all unique users have been collected.
- **Linear duplicate check:** The inner `for` loop scans every item already in `result` for each new candidate. Storing seen emails in a `Map` turns that check into an immediate lookup instead of a full pass.
- **Repeated string normalization:** Running `.trim().toLowerCase()` inside both the inner loop and the `sort` comparator allocates fresh strings thousands of times for the same addresses. Normalizing each email once and caching it alongside the user avoids all of that work.

Here is a cleaner version that keeps the first matching record for each email, leaves the original `users` array untouched, and sorts once at the end:

```js
function getUniqueSortedUsers(users) {
  const byEmail = new Map();

  for (const user of users) {
    if (!user || !user.email) continue;
    const normalized = user.email.trim().toLowerCase();
    if (!byEmail.has(normalized)) {
      byEmail.set(normalized, { user, normalized });
    }
  }

  return Array.from(byEmail.values())
    .sort((a, b) => {
      if (a.normalized < b.normalized) return -1;
      if (a.normalized > b.normalized) return 1;
      return 0;
    })
    .map((entry) => entry.user);
}
```

Storing `{ user, normalized }` in the `Map` lets the final `sort` compare precomputed strings without mutating your input objects, and `.map` unwraps the original user objects back out. If you need locale-aware ordering instead of standard code-unit order, replace the comparator with `a.normalized.localeCompare(b.normalized)`, keeping in mind that plain `<` and `>` checks are faster on large lists.

Overall, moving `sort` out of the loop and replacing the nested scan with a `Map` drops the work from O(n² log n) to O(n log n), for O(n) extra memory.
''',
    steps: [
      AssistantStep(
        'Reading getUniqueSortedUsers',
        'A nested loop, and a sort on every insert.',
      ),
      AssistantStep(
        'Rewriting with a Map',
        'Normalize each email once, sort once at the end.',
      ),
    ],
  ),
];

/// Steps for a question you type yourself.
const assistantFallbackSteps = [
  AssistantStep(
    'Reading your question',
    'There is no model behind this demo.',
  ),
  AssistantStep(
    'Explaining the screen instead',
    'What the view does while a reply streams.',
  ),
];

/// Replies to a question you type yourself, in turn; `{prompt}` is your
/// question.
const assistantFallbacks = [
  '''
You asked: "{prompt}"

This demo has no language model behind it, so it cannot actually answer that. While this reply streams in, though, watch how the page holds still around your message:

- **Your question stays parked at the top.** The moment you send it, the view lifts your prompt to the top edge of the screen so you do not have to chase it as the reply grows.
- **Room is held underneath it.** Beneath this text sits an invisible **spacer** roughly as tall as the screen. Each new line fills into that reserved room instead of pushing your question upward.
- **Earlier messages stay right above.** Everything from before is still in the same scrollable thread; drag downward at any time to peek back at the kitten names, then let go to return.

Once the answer grows tall enough to fill the viewport, that reserved space has shrunk all the way down to `0`, and the feed transitions into normal scrolling with no sudden jump. Keeping the prompt anchored lets your eyes start at the top and read downward at your own pace.
''',
  '''
You asked: "{prompt}"

There is no real model behind this demo, so I cannot answer that directly. While this text keeps streaming, though, you can see how the feed behaves once a reply grows taller than the screen:

- **Following the newest line.** As soon as the answer runs past the bottom edge, the view begins gliding downward with each new line so the **live edge** stays visible without jarring jumps.
- **Stopping when you scroll up.** Drag upward with a finger or trackpad at any point while this is streaming, and the view immediately hands control back to you. New words keep arriving below the fold while the paragraph you are reading stays completely still.
- **Jumping back in one tap.** Whenever you are parked above the bottom, a small button appears near the lower edge. Tap it to glide back to the newest line and resume `follow` behavior.

You can also scroll back down by hand: once you come to rest at the bottom, the view quietly picks up again and keeps pace with the rest of the stream.
''',
  '''
You asked: "{prompt}"

This demo has no real model wired up, so it cannot actually answer your question. Instead, while these words appear token by token, notice how the markdown stays calm and readable as it streams:

- **Finished paragraphs are left alone.** Once a paragraph, heading, or list item is complete, the renderer stops re-parsing it on every incoming token. Only the **last active block** at the very end gets re-parsed as new characters arrive.
- **Half-typed formatting is closed on the fly.** When a token opens `**bold**` text, `_italic_` emphasis, or an inline `code` span, the parser temporarily fills in the matching closing marker until the real one arrives. That is why you never see raw `**` asterisks flickering at the end of a sentence before a word finishes.
- **The page stays steady above.** Because earlier blocks are never rebuilt from scratch, completed paragraphs, tables, and code fences keep their exact layout without flashing or jumping.

Limiting parsing to the trailing block keeps scrolling smooth even on a reply that stretches across several phone screens.
''',
];
