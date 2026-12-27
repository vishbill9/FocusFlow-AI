import { useCallback, useState } from "react";

import { getUsage } from "./api";
import { useLoad } from "./useLoad";

export default function Usage() {
  const [days, setDays] = useState(14);
  const load = useCallback(() => getUsage(days), [days]);
  const { data, error } = useLoad(load);

  return (
    <section aria-labelledby="usage-title">
      <h2 id="usage-title">AI usage</h2>
      <label className="inline">
        Period
        <select value={days} onChange={(e) => setDays(Number(e.target.value))}>
          <option value={7}>Last 7 days</option>
          <option value={14}>Last 14 days</option>
          <option value={30}>Last 30 days</option>
        </select>
      </label>
      {error && <p role="alert" className="error">{error}</p>}
      {data && data.length === 0 && <p>No AI calls in this period.</p>}
      {data && data.length > 0 && (
        <table>
          <caption>Calls per day and model. A call that failed went on to the next model.</caption>
          <thead>
            <tr>
              <th scope="col">Day</th>
              <th scope="col">Model</th>
              <th scope="col">Calls</th>
              <th scope="col">Answered</th>
              <th scope="col">As fallback</th>
              <th scope="col">Avg time</th>
              <th scope="col">Tokens in / out</th>
            </tr>
          </thead>
          <tbody>
            {data.map((r) => (
              <tr key={`${r.date}-${r.model}`}>
                <td>{r.date}</td>
                <td>{r.model}</td>
                <td>{r.calls}</td>
                <td>{r.ok}</td>
                <td>{r.fallback}</td>
                <td>{(r.avg_latency_ms / 1000).toFixed(1)} s</td>
                <td>
                  {r.input_tokens} / {r.output_tokens}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </section>
  );
}
