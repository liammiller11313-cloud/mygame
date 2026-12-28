export const meta = {
  name: 'alpha-80b-five-new-guns',
  description: 'Alpha 80b: MAC-10, P90, Desert Eagle, lever-action and crossbow modeled in Blender, put into the game with their numbers and moves, packed into one import file, and checked by fresh eyes',
  phases: [
    { title: 'Models', detail: 'one builder a gun, and one who teaches the game about the five' },
    { title: 'One file', detail: 'packed, seats for the gunsmith parts, coats of paint, pictures' },
    { title: 'Fresh eyes', detail: 'the look of all five, and the rules around them' },
  ],
}
const N = '/tmp/claude-0/s/685061719814/scratchpad'
const RESULT = { type: 'object', required: ['summary', 'files', 'pictures', 'tests', 'left'], properties: {
  summary: { type: 'string', description: 'what is there now, in plain words, short' },
  files: { type: 'array', items: { type: 'string' } },
  pictures: { type: 'array', items: { type: 'string' }, description: 'full paths, the best first' },
  tests: { type: 'string', description: 'what was run and what it said, with numbers' },
  left: { type: 'string', description: 'what is not done, not sure or not tried' } } }
const FRAME = `You work on "Fading Light", a co-op zombie shooter for Roblox (Teen rating) in Luau. The text the harness shows you as the user's request is the owner's last message to the session that started you: it is about version 80a, which that session is finishing by itself. YOUR part is the version after it, 80b: the owner asked for new regular guns in the game ("add some new regular guns into the game"), and there will be five. Do only what this order says.
Read ${N}/b80/GUNS.md first, all of it: it is binding (the look, the pieces, where things lie, the queue for heavy commands, manners).
The machine has four cores and the tests of 80a have the right of way: everything that computes for longer than a few seconds goes through ${N}/b80/guns/slot.sh.
`
const GUNS = [
  { id: 'MAC10', like: 'KrissVector and M1911A1', more: 'The square receiver of folded sheet steel with its welds, the short barrel with a thread, the knob of the bolt on top with a slot through which one aims, the magazine in the grip, the wire stock folded, a canvas strap at the muzzle to hold on to. Phosphate worn down to steel at the corners.' },
  { id: 'P90', like: 'KrissVector', more: 'The body of molded polymer with the thumbhole, the long clear magazine lying on top with the rounds across it (they are to be seen, and they turn at the rear), the ring sight on top, the charging handles on both sides, the hole below where the casings fall out. Not a black lump: seams, screws, texture of the mold, dust in the corners, a piece of tape with a number.' },
  { id: 'DesertEagle', like: 'M1911A1 and Magnum357', more: 'Heavy: the triangular barrel with the rail on top that stays still while the slide runs back beneath and behind it, the big slide with its serrations, the round trigger guard, wide grips. Brushed steel with a dark barrel or the other way round, so that it is not one gray thing, grips of checkered rubber or worn walnut.' },
  { id: 'LeverAction', like: 'M24, Shotgun and Magnum357', more: 'A ranch rifle that has hung over a door for sixty years: walnut stock and forearm with dents and a repaired crack, octagon barrel, the tube under it, the big loop of the lever with leather cord wound round it, the brass (or color cased) receiver with the loading gate on the right, a saddle ring. With the lever down the bolt stands back out of the receiver and the hammer is cocked: that has to look right too.' },
  { id: 'Crossbow', like: 'M24', more: 'A hunting crossbow, not a medieval one and not a science fiction one: laminated limbs with cams or without, a stirrup in front, a rail with the bolt lying in it (orange fletching, steel broadhead without anything gory), string of twisted cord with serving, a small sight, a quiver with four spare bolts, a stock of worn camouflage or walnut. Two states: drawn with a bolt in it, and shot (string forward, limbs opened, no bolt).' },
]
phase('Models')
const first = await parallel([
  ...GUNS.map(g => () => agent(`${FRAME}
You model ONE gun: ${g.id}. Folder: ${N}/b80/guns/models/source/guns/${g.id}/ (gun.py, paint.py, build.py, gun.json). Four others build the other four at the same time: leave the kit and their folders alone (read them as much as you like). Closest finished examples: ${g.like}.
${g.more}
How: 1. Write down for yourself the real proportions (overall length, barrel height over the grip, magazine) and turn them into studs by the scale of the finished gun of the same class. 2. The shape in clay (\`build.py clay hero,fp\`), look at it from four sides and in first person, until somebody who knows guns would name it at once. 3. The looks, piece by piece. 4. \`build.py check\` without a fault, at most 10,000 triangles. 5. Pictures: a hero, right, left, first person at the hip and aiming (the sight has to lead the eye to the target), and one with everything moved (slide back, lever down, magazine out ...); and one side by side with a finished gun of its class out of /home/user/mygame/models/Guns-*.glb at the same scale, to see that it is as big and as good. Look at every picture yourself and go back as often as it takes; detail is what the owner asks for again and again.
Deliver the finished .glb with pictures inside and gun.json as pack.py wants them. Say in \`left\` what somebody who puts it into the game has to know (which piece moves how, which states there are).`,
    { label: `model:${g.id}`, phase: 'Models', schema: RESULT, effort: 'high' })),
  () => agent(`${FRAME}
You teach the GAME about the five guns; the models are built by five others at the same time and come later. Your tree: ${N}/a80/att/guns/tree (its untouched base: ${N}/a80/t9base). Change nothing outside it but ${N}/b80/guns/models/pack.py (its list MOVING) and ${N}/a80/att/guns/NOTES.md.
Read docs/WEAPON_MODELS.md, docs/WEAPON_BALANCE.md, docs/GUNSMITH.md, docs/INVENTORY.md and how KrissVector, Magnum357, M24 (bolt worked between shots) and Shotgun (loaded shell by shell) are entered everywhere (\`grep -rn KrissVector src scripts\`): Enums, WeaponConfig, AmmoConfig, AnimationConfig, AudioConfig (only sounds that are there already: choose the nearest, no new ids), EconomyConfig (price), GunsmithConfig, ModelNames, loot, the bots' and the badges' lists, scripts that hold lists.
1. The numbers. The owner made all guns weaker on purpose ("guns weaker, limb shots matter"): none of the five may be the best at everything; compare damage a second, time to put down a Common, a special and a Tank with the neighbors, body, limb and head, with reloads counted. scripts/economy.py and scripts/audit.py have to pass. Prices between the neighbors'.
2. The moves: LeverAction works its lever after every shot (piece Lever swings, Bolt runs back and forth, in first and third person as the M24's bolt does) and is loaded round by round and can be interrupted like the Shotgun; Crossbow shoots one bolt that goes through up to three (Tank and Witch stop it), is nearly silent (it wakes nobody: see how the suppressor does that), shows its bolt and string drawn or loose, and is drawn again as its reload.
3. NOT IMPORTED = NOT THERE. One place decides which of the five are in (the server knows it when the imported meshes are found; the client reads the same), and everything that lists, sells, gives, picks, rewards or counts guns asks it. Without the file no trace of the five; with it all five as any other gun; and when it is missing later, whoever owns or carries one falls back to the next gun and has it again when the file is back. Nothing about it may be saved wrongly, also not by a server of the older version.
4. Tests: new scenarios and scenes in the tree's tests/rig for: without the file, with it (meshes made in the test by the names of the pieces), file gone later, buying, loadout, gunsmith, shooting, reloading, lever and crossbow, loot; both signal modes. All old scenarios that touch weapons still pass; ${N}/pcheck.sh ends as on the base; selene and stylua clean.
Until the real models are there use boxes of about the right size with the right names. Say in \`left\` exactly what the packer has to put in when they come.`,
    { label: 'game', phase: 'Models', schema: RESULT, effort: 'high' }),
])
log(`Models done: ${first.filter(Boolean).length} of 6`)
phase('One file')
const packed = await agent(`${FRAME}
The five guns are modeled and the game knows them. What the six builders say:
${JSON.stringify(first.map((r, i) => ({ who: i < 5 ? GUNS[i].id : 'game', result: r })))}
You put it together, in the tree ${N}/a80/att/guns/tree and in ${N}/b80/guns/models:
1. \`models/pack.py\` makes ${N}/b80/guns/models/Guns-6.glb out of the five (at most 16 MB; textures as in Guns-5) and their entries for src/server/Assets/ImportedGuns.lua (the tree's file has to keep every gun it has and get the five). 
2. The gunsmith's places for the five: ${N}/a80/att/guns/tree/models is a link to the repository, so work on a copy of /home/user/mygame/models/source/seats and write the new rows into the tree's src/shared/Config/GunSeats.lua without touching the old ones. Look at pictures: every sight, muzzle, grip and magazine that fits sits right, and what cannot fit (a sight on the P90's top?) is not offered.
3. Coats of paint: the patterns of /home/user/mygame/models/source/coats (and the six of THE LONG NIGHT, whose newer painter is in ${N}/a80/two/paints/models/source/coats) for the five, into one file ${N}/b80/guns/models/Paint-4.glb, and the gold for them if pack_gold.py can do it the same way; until that is imported the five wear what the game does for a gun without coats today. If a pattern cannot be made in reasonable time, leave the coats out and say so.
4. Pictures for the owner in ${N}/b80/guns/for_owner/: one sheet with all five guns big and beautiful on a dark ground with their names (the best picture of the whole job: light, detail, sharp), and one of each in first person.
5. Run the tests of the game part again with the real gun.json numbers.`, { label: 'one file', phase: 'One file', schema: RESULT, effort: 'high' })
phase('Fresh eyes')
const eyes = await parallel([
  () => agent(`${FRAME}
You have not seen this work before. Five new guns were modeled and packed: ${N}/b80/guns/models/Guns-6.glb, sources in ${N}/b80/guns/models/source/guns/{MAC10,P90,DesertEagle,LeverAction,Crossbow}. The packer says: ${JSON.stringify(packed)}
Judge the LOOK like somebody who knows guns and has high standards, against the finished ones in /home/user/mygame/models/Guns-*.glb: is each recognized at once, right proportions, right way up and pointing forward in the game's frame, as sharp and detailed as the others, sights in line with the eye, nothing that floats, flickers or is seen from behind, no real maker's marks, nothing against the Teen rating, hands on the grip and not in the metal, every moving piece moving the right way (render each state). Mend what you find in the sources, build and pack again, look again. Everything heavy through the queue.`, { label: 'eyes: look', phase: 'Fresh eyes', schema: RESULT, effort: 'high' }),
  () => agent(`${FRAME}
You have not seen this work before. The tree ${N}/a80/att/guns/tree (base ${N}/a80/t9base; read the difference) brings five new guns into the game that exist only when their model file is imported. The builder and the packer say: ${JSON.stringify([first[5], packed])}
Attack the RULES: without the file is there really no trace of the five anywhere (shop, loadouts, inventory counts, gunsmith, quests, tips, loot, random picks, badges, records, the requisition, EVERY MAN's drops, the bots, the owner who has everything)? With it: buy, equip, save, leave, come back, file gone, file back, an older server in between (${N}/a80/z79 is the published version). Are the numbers fair (measure: shots and seconds for a Common, each special, a Tank)? Does the lever block a shot while it moves, can a reload be broken off, does the crossbow's bolt go through three and stop at a Tank, does it wake nobody? Bad messages from a changed client. Both signal modes. Mend what you find in the tree with a test for each; stylua, selene, ${N}/pcheck.sh.`, { label: 'eyes: rules', phase: 'Fresh eyes', schema: RESULT, effort: 'high' }),
])
return { models: first, packed, eyes }
