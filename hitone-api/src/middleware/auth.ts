import type { FastifyReply, FastifyRequest } from "fastify";
import { authenticateRequest, type AuthenticatedUser } from "../services/privy.js";

declare module "fastify" {
  interface FastifyRequest {
    user?: AuthenticatedUser;
  }
}

export async function requireAuth(
  request: FastifyRequest,
  reply: FastifyReply
): Promise<void> {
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
  } catch (error) {
    const message = error instanceof Error ? error.message : "Authentication failed";
    reply.code(401).send({ error: message });
  }
}
