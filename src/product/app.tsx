import type { Address } from "viem";
import { Presentation } from "lucide-react";
import { RadiantDemosa103Abi, RadiantDemosa103Address } from "../contracts";
import { chain, publicClient } from "../lib/chain";
import { G, P, T, day, gd, left, many, same, type Ctx, type Product, type View } from "../studio/kit";

const address = RadiantDemosa103Address[chain.id];
const load = (user: Address) => publicClient.readContract({ address: address!, abi: RadiantDemosa103Abi, functionName: "look", args: [user], authorizationList: undefined });
type Data = Awaited<ReturnType<typeof load>>;
const team = (id: number, n: number, name: string, line: string, votes: number, mine: number, prize: number) => ({ id: BigInt(id), owner: P(n), name, line, link: "https://goodbuildit.xyz", votes: BigInt(votes), mine: BigInt(mine), prize: G(prize), paid: false });
const sample: Data = { time: T, title: "GoodBuild UNILAG demo day", ends: T + 93000n, pool: G(20000), voters: 88n, spent: 17n, back: 0n, entered: true, teams: [team(0, 2, "QueueLess", "Wait anywhere, not in line", 121, 4, 10000), team(1, 1, "NoteDrop", "Sell your lecture notes", 104, 0, 6000), team(2, 3, "SolarShare", "Book an hour of charge", 77, 1, 4000), team(3, 4, "FitFam", "Seven day challenges", 51, 0, 0)] };
const safeLink = (link: string) => /^https:[/][/][^ ]+[.][^ ]+$/.test(link);

function view({ d, me, boss, now }: Ctx<Data>): View {
  const open = d.ends > 0n && now < Number(d.ends), ended = d.ends > 0n && !open, ranked = [...d.teams].sort((a, b) => Number(b.votes - a.votes) || Number(a.id - b.id)), won = ended && d.teams.find((t) => same(t.owner, me) && t.prize > 0n && !t.paid), free = 25 - Number(d.spent);
  return {
    scene: <div className="podium">{[1, 0, 2].map((i) => <div key={i} className={"p" + i}><span>{ranked[i]?.name ?? "Open"}</span><small>{ranked[i] ? many(ranked[i].votes, "vote") : "No team yet"}</small><i>{i + 1}</i></div>)}</div>,
    stats: [["Prize", gd(d.pool)], ["Teams", String(d.teams.length)], open ? ["Voting ends", left(d.ends, now)] : ["Voters", String(d.voters)]],
    title: won ? "You won " + gd(won.prize) : d.back > 0n ? "Some of the prize wasn’t won" : !d.ends ? (boss ? "Set the date" : "Opening soon") : ended ? (ranked[0]?.votes ? ranked[0].name + " takes it" : "That’s a wrap") : !d.entered && !d.spent ? "Demo or vote" : free > 0 ? "You have " + many(free, "point") + " left" : "All points used", text: won ? "Collect it below." : d.back > 0n ? "Your share comes back to you." : !d.ends ? "Name the day and choose how long voting runs." : ended ? "Winners can collect now." : "One vote costs 1 point, two cost 4, three cost 9. Spread them out.",
    acts: [won && { label: "Collect " + gd(won.prize), done: "Congratulations", method: "claimPrize", args: () => [won.id] }, d.back > 0n && { label: "Take back " + gd(d.back), done: "Back in your wallet", method: "takeBack" }, boss && !d.ends && { label: "Open demo day", done: "Doors open", method: "openDay", fields: [{ key: "title", label: "What’s it called?", kind: "text", hint: "UNILAG demo day" }, { key: "days", label: "Voting runs for", kind: "pick", start: "3", options: [["1", "1 day"], ["3", "3 days"], ["7", "1 week"], ["14", "2 weeks"]] }], args: (f) => [f.text("title"), f.int("days")] },
      open && !d.entered && { label: "Enter your team", done: "You’re in", method: "enter", fields: [{ key: "name", label: "Team name", kind: "text", hint: "QueueLess" }, { key: "line", label: "What it does, in one line", kind: "text", hint: "Wait anywhere, not in line" }, { key: "link", label: "Where to try it", kind: "text", hint: "https://…" }], args: (f) => { if (!safeLink(f.text("link"))) throw new Error("The link needs to start with https://"); return [f.text("name"), f.text("line"), f.text("link")]; } }, open && { label: "Add to the prize", done: "The prize just grew", method: "addPrize", fields: [{ key: "amount", label: "Amount (G$)", kind: "gd", hint: "500" }], args: (f) => [f.gd("amount")], spend: (f) => f.gd("amount") }],
    list: { title: "Teams", empty: "No teams yet.", cards: ranked.map((t) => { const most = [5, 4, 3, 2, 1].find((n) => n * n <= free + Number(t.mine) ** 2) ?? 0; return { id: String(t.id), title: t.name, value: many(t.votes, "vote"), note: t.line, tag: t.prize ? (ended ? "Won " : "On for ") + gd(t.prize) : t.mine ? "You gave " + t.mine : undefined, tone: "good" as const, more: safeLink(t.link) ? <a href={t.link} target="_blank" rel="noreferrer nofollow">Try the demo</a> : undefined, acts: [open && !same(t.owner, me) && most > 0 && { label: t.mine ? "Change my votes" : "Vote", done: "Votes in", method: "vote", fields: [{ key: "votes", label: "How many votes?", kind: "pick", start: String(t.mine || 1n), options: Array.from({ length: most + (t.mine ? 1 : 0) }, (_, i) => { const n = t.mine ? i : i + 1; return [String(n), n ? many(n, "vote") + ", " + many(n * n, "point") : "Take them back"] as [string, string]; }) }], args: (f) => [t.id, f.int("votes")] }] }; }) },
  };
}

export const product: Product<Data> = { address, abi: RadiantDemosa103Abi, icon: Presentation, load, sample, view,
  layout: [["stage",["words","scene","picture"]],["judges",["next","extra","stats","list","how"]]],
  how: [
  "The owner names the day and sets when voting ends. Anyone can add to the prize.",
  "Teams enter with a name, a line and a link.",
  "Everyone gets 25 points. One vote costs 1 point, two cost 4, three cost 9, four cost 16, five cost 25.",
  "So spreading your votes counts for more than piling them on one team.",
  "When voting ends, the top three share the prize 50, 30 and 20. If two teams tie, the one that entered first goes ahead.",
  "If fewer than three teams get votes, what’s left goes back to the people who put it in."
] };
