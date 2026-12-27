import { type FormEvent, useState } from "react";

import { type AiConfig, explain, getConfig, patchConfig } from "./api";
import { useLoad } from "./useLoad";

type NumberField =
  | "ai_timeout_ms"
  | "per_user_daily_ai"
  | "per_ip_daily_ai"
  | "monthly_request_cap"
  | "monthly_budget_usd";

const NUMBERS: [NumberField, string, number, number][] = [
  ["ai_timeout_ms", "Time limit per AI call (ms)", 2000, 60000],
  ["per_user_daily_ai", "AI calls per account per day", 0, 500],
  ["per_ip_daily_ai", "AI calls per network address per day", 0, 2000],
  ["monthly_request_cap", "AI calls per month, all accounts", 0, 100000],
  ["monthly_budget_usd", "Monthly AI budget (USD)", 0, 1000],
];

export default function Settings() {
  const { data, error, setData } = useLoad(getConfig);
  const [draft, setDraft] = useState<Partial<AiConfig>>({});
  const [status, setStatus] = useState<string | null>(null);

  if (error) return <p role="alert" className="error">{error}</p>;
  if (!data) return <p>Loading…</p>;
  const value = { ...data, ...draft };

  async function save(changes: Partial<AiConfig>, done: string) {
    try {
      const next = await patchConfig(changes);
      setData(next);
      setDraft({});
      setStatus(done);
    } catch (e) {
      setStatus(explain(e));
    }
  }

  function toggleAi() {
    const turnOff = data!.ai_enabled;
    if (turnOff && !window.confirm("Turn the AI coach off for everyone now?")) return;
    void save({ ai_enabled: !turnOff }, turnOff ? "AI coach is off." : "AI coach is on.");
  }

  function submit(e: FormEvent) {
    e.preventDefault();
    void save(draft, "Settings saved.");
  }

  return (
    <section aria-labelledby="settings-title">
      <h2 id="settings-title">AI settings</h2>
      <div className={`switch ${data.ai_enabled ? "on" : "off"}`}>
        <p>
          The AI coach is <strong>{data.ai_enabled ? "on" : "off"}</strong>. When it is off, the
          app shows summaries made on the phone from the session numbers.
        </p>
        <button type="button" onClick={toggleAi}>
          {data.ai_enabled ? "Turn AI off" : "Turn AI on"}
        </button>
      </div>
      <form onSubmit={submit}>
        <label>
          Main model
          <input
            value={value.primary_model}
            pattern="[a-z0-9][a-z0-9._:\-]{1,63}"
            onChange={(e) => setDraft({ ...draft, primary_model: e.target.value })}
          />
        </label>
        <label>
          Backup model
          <input
            value={value.fallback_model}
            pattern="[a-z0-9][a-z0-9._:\-]{1,63}"
            onChange={(e) => setDraft({ ...draft, fallback_model: e.target.value })}
          />
        </label>
        {NUMBERS.map(([key, label, min, max]) => (
          <label key={key}>
            {label}
            <input
              type="number"
              min={min}
              max={max}
              step={key === "monthly_budget_usd" ? 0.5 : 1}
              value={value[key]}
              onChange={(e) => setDraft({ ...draft, [key]: Number(e.target.value) })}
            />
          </label>
        ))}
        <button type="submit" disabled={Object.keys(draft).length === 0}>
          Save changes
        </button>
      </form>
      {status && <p role="status">{status}</p>}
      <p className="note">Last changed {new Date(data.updated_at).toLocaleString()}.</p>
    </section>
  );
}
