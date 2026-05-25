import type { FastifyReply, FastifyRequest } from "fastify";
import { type AuthenticatedUser } from "../services/privy.js";
declare module "fastify" {
    interface FastifyRequest {
        user?: AuthenticatedUser;
    }
}
export declare function requireAuth(request: FastifyRequest, reply: FastifyReply): Promise<void>;
