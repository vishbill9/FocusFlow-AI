import { useState } from "react";

import { signOut } from "./api";
import Login from "./Login";
import Overview from "./Overview";
import Settings from "./Settings";
import Usage from "./Usage";

const PAGES = { overview: "Overview", usage: "AI usage", settings: "AI settings" } as const;
type Page = keyof typeof PAGES;

export default function App() {
  const [signedIn, setSignedIn] = useState(false);
  const [page, setPage] = useState<Page>("overview");

  if (!signedIn) return <Login onSignedIn={() => setSignedIn(true)} />;

  return (
    <div className="shell">
      <header>
        <h1>FocusFlow AI admin</h1>
        <nav aria-label="Pages">
          {(Object.keys(PAGES) as Page[]).map((p) => (
            <button
              key={p}
              type="button"
              aria-current={page === p ? "page" : undefined}
              onClick={() => setPage(p)}
            >
              {PAGES[p]}
            </button>
          ))}
        </nav>
        <button
          type="button"
          className="quiet"
          onClick={() => {
            signOut();
            setSignedIn(false);
          }}
        >
          Sign out
        </button>
      </header>
      <main>
        {page === "overview" && <Overview />}
        {page === "usage" && <Usage />}
        {page === "settings" && <Settings />}
      </main>
      <footer>
        Numbers only: no names, emails, session readings or AI text are shown here. Demo
        sessions and the synthetic judge account are counted apart.
      </footer>
    </div>
  );
}
