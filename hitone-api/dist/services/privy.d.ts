import { PrivyClient } from "@privy-io/node";
export interface AuthenticatedUser {
    userId: string;
    accessToken: string;
    walletAddress: string;
    walletId: string;
}
export declare function getPrivyClient(): PrivyClient;
export declare function verifyAccessToken(accessToken: string): Promise<string>;
export declare function resolveUserWallet(userId: string): Promise<{
    walletAddress: string;
    walletId: string;
}>;
export declare function authenticateRequest(accessToken: string): Promise<AuthenticatedUser>;
/** Confirms Privy server credentials without exposing secrets. */
export declare function checkPrivyCredentials(): Promise<{
    ok: boolean;
    appIdPrefix: string;
    secretLength: number;
    detail?: string;
}>;
export declare function buildAuthorizationContext(accessToken: string): {
    authorization_private_keys: string[];
    user_jwts?: undefined;
} | {
    user_jwts: string[];
    authorization_private_keys?: undefined;
};
