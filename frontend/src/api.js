// Fine couche d'accès aux deux back-ends.
// Toutes les requêtes passent par la même origine (Nginx), donc le cookie de
// session « sid » est transmis automatiquement. credentials:'include' garantit
// le comportement même en développement via le proxy Vite.
async function request(url, options = {}) {
  const res = await fetch(url, {
    credentials: "include",
    headers: { "Content-Type": "application/json" },
    ...options,
  });
  if (!res.ok) {
    let msg = `Erreur ${res.status}`;
    try {
      const body = await res.json();
      if (body.error) msg = body.error;
    } catch (_) {}
    const err = new Error(msg);
    err.status = res.status;
    throw err;
  }
  return res.status === 204 ? null : res.json();
}

// --- Auth-service (Node) ---
export const auth = {
  register: (username, password) =>
    request("/auth/register", { method: "POST", body: JSON.stringify({ username, password }) }),
  login: (username, password) =>
    request("/auth/login", { method: "POST", body: JSON.stringify({ username, password }) }),
  logout: () => request("/auth/logout", { method: "POST" }),
  me: () => request("/auth/me"),
};

// --- Task-service (Spring Boot) ---
export const tasks = {
  // VERSION N+1 : filtre et champ « priority » (LOW | MEDIUM | HIGH)
  list: (priority) => request(priority ? `/api/tasks?priority=${priority}` : "/api/tasks"),
  create: (title, priority) =>
    request("/api/tasks", { method: "POST", body: JSON.stringify({ title, priority }) }),
  update: (id, patch) =>
    request(`/api/tasks/${id}`, { method: "PUT", body: JSON.stringify(patch) }),
  remove: (id) => request(`/api/tasks/${id}`, { method: "DELETE" }),
};
