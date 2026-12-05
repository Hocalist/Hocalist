import type { RequestCategory } from './dashboard-requests';

const filler = new Set(['a', 'an', 'and', 'or', 'for', 'the', 'with', 'of', 'to', 'in', 'my', 'new', 'used', 'work', 'gear']);
const aliases: Record<string, string[]> = {
  'TVs & audio': ['television', 'smart tv', 'oled', 'qled', 'flat screen', 'roku tv', 'soundbar'],
  'TV mounting': ['mount tv', 'mount a tv', 'hang tv', 'hang television', 'wall mount tv'],
  'Sofas & chairs': ['couch', 'sectional', 'loveseat', 'futon', 'sleeper sofa'],
  'Chairs & recliners': ['armchair', 'rocking chair', 'office chair', 'gaming chair', 'recliner'],
  'Tables & desks': ['nightstand', 'standing desk', 'dining table', 'end table', 'coffee table'],
  'Beds & mattresses': ['bed frame', 'bunk bed', 'box spring', 'headboard'],
  'Phones & tablets': ['iphone', 'ipad', 'android phone', 'samsung galaxy', 'kindle'],
  'Computers & monitors': ['laptop', 'macbook', 'chromebook', 'desktop pc', 'gaming pc', 'display monitor'],
  'Phone repair': ['fix iphone', 'cracked screen', 'fix my phone', 'phone battery replacement'],
  'Computer repair': ['fix laptop', 'laptop repair', 'fix computer', 'repair macbook', 'fix my pc'],
  'Audio equipment': ['headphone', 'microphone', 'speaker', 'turntable', 'earbud'],
  Gaming: ['playstation', 'xbox', 'nintendo switch', 'game console', 'gaming controller'],
  Bikes: ['bicycle', 'mountain bike', 'road bike', 'e bike', 'ebike'],
  'Bicycle repair': ['bike repair', 'bike tune up', 'fix my bike', 'repair my bike', 'bicycle tune up'],
  'Team sports': ['pickleball paddle', 'baseball glove', 'hockey skates', 'volleyball net', 'basketball hoop', 'soccer cleats'],
  'Fitness equipment': ['treadmill', 'dumbbell', 'weight bench', 'elliptical', 'kettlebell'],
  'Refrigerators & freezers': ['fridge', 'mini fridge', 'deep freezer'],
  'Washers & dryers': ['washing machine', 'washer dryer', 'laundry machine'],
  'Stoves & ovens': ['kitchen range', 'cooktop', 'gas range'],
  'Small appliances': ['air fryer', 'blender', 'coffee maker', 'instant pot', 'toaster', 'microwave'],
  'Appliance repair': ['fix fridge', 'repair refrigerator', 'washer repair', 'fix my dryer', 'dishwasher repair'],
  'Sewing equipment': ['sewing machine', 'serger', 'embroidery machine'],
  'Power tools': ['cordless drill', 'impact driver', 'table saw', 'circular saw', 'nail gun'],
  'Mowers & trimmers': ['lawn mower', 'weed eater', 'string trimmer', 'grass cutter'],
  'Air conditioning & heating': ['ac repair', 'hvac', 'air conditioner', 'heat pump', 'furnace repair'],
  Plumbing: ['plumber', 'leaky faucet', 'clogged drain', 'clogged sink', 'water heater repair', 'toilet repair', 'pipe leak'],
  'Electrical work': ['electrician', 'replace outlet', 'ceiling fan installation', 'circuit breaker'],
  'House cleaning': ['housekeeper', 'maid service', 'clean my house', 'home cleaning'],
  'Move-in or move-out cleaning': ['move out clean', 'move in clean', 'end of lease cleaning'],
  'Carpet & upholstery cleaning': ['carpet clean', 'couch cleaning', 'steam clean', 'rug cleaning'],
  'Pressure washing': ['power wash', 'pressure wash', 'driveway cleaning'],
  'Lawn mowing': ['mow lawn', 'cut grass', 'grass cutting', 'mow my lawn', 'lawn cutting'],
  'Tree trimming': ['trim tree', 'tree pruning', 'tree cutting', 'remove branch'],
  'Yard cleanup': ['leaf removal', 'yard clean up', 'rake leaves'],
  'Junk removal': ['haul away', 'trash pickup', 'take my junk', 'debris removal'],
  'Local moving': ['mover', 'move apartment', 'moving truck', 'moving help'],
  'Furniture assembly': ['assemble furniture', 'assemble desk', 'ikea assembly', 'put together furniture'],
  'Auto detailing': ['car detailing', 'car detail', 'interior car cleaning'],
  'Mobile mechanic': ['mechanic', 'mobile auto repair', 'car wont start'],
  'Pet sitting': ['pet sitter', 'dog sitter', 'cat sitting', 'pet boarding'],
  'Dog walking': ['dog walker', 'walk my dog'],
  Grooming: ['dog groomer', 'pet groomer', 'dog haircut'],
  Tutoring: ['math tutor', 'tutor', 'homework help', 'test prep'],
  Photography: ['photographer', 'headshot', 'photo shoot', 'photoshoot'],
  Videography: ['videographer', 'wedding video', 'video production'],
  Painting: ['painter', 'paint house', 'paint room', 'interior paint'],
};

function stem(term: string) {
  if (term.length > 4 && term.endsWith('ies')) return term.slice(0, -3) + 'y';
  return term.length > 2 && term.endsWith('s') && !/(ss|us|is)$/.test(term) ? term.slice(0, -1) : term;
}

function words(value: string) {
  return (value.normalize('NFKD').toLowerCase().match(/[a-z0-9]+/g) ?? [])
    .filter(word => !filler.has(word)).map(stem);
}

export function suggestCategory(title: string, choices: RequestCategory[]) {
  const tokens = words(title);
  if (!tokens.length) return null;
  const phrase = ` ${tokens.join(' ')} `;
  const parents = new Set(choices.map(category => category.parentId));
  const scored = choices.flatMap(category => {
    const label = words(category.label);
    if (!label.length || label[0] === 'other') return [];
    const score = new Set(label.filter(word => tokens.includes(word)));
    const labelMatch = label.length > 1 && phrase.includes(` ${label.join(' ')} `);
    const alias = Math.max(0, ...(aliases[category.label] ?? []).map(value => {
      const terms = words(value);
      return phrase.includes(` ${terms.join(' ')} `) ? 9 + terms.length * 4 : 0;
    }));
    const weak = [...score].filter(word => word.length > 2 || word === 'tv' || word === 'ac').length;
    const base = (labelMatch ? 13 : 0) + weak * 4 + alias;
    return base ? [{ category, score: base + (parents.has(category.id) ? 0 : 1) }] : [];
  }).sort((a, b) => b.score - a.score);
  const first = scored[0];
  return first && first.score >= 4 && (!scored[1] || first.score - scored[1].score >= 5) ? first.category : null;
}
