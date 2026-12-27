import { getOverview } from "./api";
import { useLoad } from "./useLoad";

export default function Overview() {
  const { data, error } = useLoad(getOverview);
  if (error) return <p role="alert" className="error">{error}</p>;
  if (!data) return <p>Loading…</p>;
  const tiles: [string, string][] = [
    ["Accounts", String(data.users)],
    ["New accounts, 7 days", String(data.new_users_7d)],
    ["Sessions, 7 days", String(data.sessions_7d)],
    ["Focus minutes, 7 days", String(data.focus_min_7d)],
    ["AI calls, 24 hours", String(data.ai_calls_24h)],
    ["AI calls this month", String(data.ai_calls_month)],
    [
      "AI calls answered, 7 days",
      data.ai_success_rate_7d === null ? "No calls" : `${Math.round(data.ai_success_rate_7d * 100)}%`,
    ],
    ["AI cost this month", `$${data.ai_cost_month_usd.toFixed(2)}`],
  ];
  return (
    <section aria-labelledby="overview-title">
      <h2 id="overview-title">Overview</h2>
      <dl className="tiles">
        {tiles.map(([label, value]) => (
          <div key={label}>
            <dt>{label}</dt>
            <dd>{value}</dd>
          </div>
        ))}
      </dl>
      <p className="note">
        Plus {data.synthetic_users} synthetic judge account
        {data.synthetic_users === 1 ? "" : "s"}, not counted above.
      </p>
    </section>
  );
}
