import { useCallback, useEffect, useState } from "react";

import { explain } from "./api";

/** Loads data once (and on reload()); keeps the error as plain words. */
export function useLoad<T>(load: () => Promise<T>) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const reload = useCallback(() => {
    setError(null);
    load().then(setData, (e: unknown) => setError(explain(e)));
  }, [load]);
  useEffect(reload, [reload]);
  return { data, error, reload, setData };
}
