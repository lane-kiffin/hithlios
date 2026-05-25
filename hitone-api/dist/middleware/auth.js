import { authenticateRequest } from "../services/privy.js";
export async function requireAuth(request, reply) {
    const header = request.headers.authorization;
    if (!header?.startsWith("Bearer ")) {
        reply.code(401).send({ error: "Missing Bearer token" });
        return;
    }
    const token = header.slice("Bearer ".length).trim();
    if (!token) {
        reply.code(401).send({ error: "Missing Bearer token" });
        return;
    }
    try {
        request.user = await authenticateRequest(token);
    }
    catch (error) {
        const message = error instanceof Error ? error.message : "Authentication failed";
        reply.code(401).send({ error: message });
    }
}
//# sourceMappingURL=auth.js.map