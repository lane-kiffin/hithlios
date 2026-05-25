import { PrivyClient } from "@privy-io/node";
import { loadEnv } from "../config/env.js";

export interface AuthenticatedUser {
  userId: string;
  accessToken: string;
  walletAddress: string;
  walletId: string;
}

let privyClient: PrivyClient | null = null;

export function getPrivyClient(): PrivyClient {
  if (privyClient) return privyClient;
  const env = loadEnv();
  privyClient = new PrivyClient({
    appId: env.PRIVY_APP_ID,
    appSecret: env.PRIVY_APP_SECRET,
  });
  return privyClient;
}

function formatPrivyError(error: unknown, step: string): Error {
  const message =
    error instanceof Error ? error.message : "Authentication failed";
  const status =
    typeof error === "object" &&
    error !== null &&
    "status" in error &&
    typeof (error as { status?: unknown }).status === "number"
      ? (error as { status: number }).status
      : undefined;

  if (status === 401 && message.includes("Invalid app ID or app secret")) {
    return new Error(
      `${step}: Privy API rejected server credentials (check PRIVY_APP_ID and PRIVY_APP_SECRET in Railway, then redeploy)`
    );
  }

  return new Error(`${step}: ${message}`);
}

export async function verifyAccessToken(accessToken: string): Promise<string> {
  const privy = getPrivyClient();
  try {
    const claims = await privy.utils().auth().verifyAuthToken(accessToken);
    return claims.user_id;
  } catch (error) {
    throw formatPrivyError(error, "Token verification failed");
  }
}

type LinkedAccount = {
  type?: string;
  address?: string;
  id?: string | null;
  wallet_client?: string;
  chain_type?: string;
  connector_type?: string;
};

function isEmbeddedEthereumWallet(account: LinkedAccount): account is LinkedAccount & { id?: string | null; address: string } {
  return (
    account.type === "wallet" &&
    account.chain_type === "ethereum" &&
    account.wallet_client === "privy" &&
    account.connector_type === "embedded" &&
    Boolean(account.address)
  );
}

export async function resolveUserWallet(
  userId: string
): Promise<{ walletAddress: string; walletId: string }> {
  const privy = getPrivyClient();
  let user;
  try {
    user = await privy.users()._get(userId);
  } catch (error) {
    throw formatPrivyError(error, "Failed to load Privy user");
  }
  const linkedAccounts = (user.linked_accounts ?? []) as LinkedAccount[];

  const embedded = linkedAccounts.find(isEmbeddedEthereumWallet);
  if (!embedded?.address) {
    throw new Error("No embedded Ethereum wallet found for user");
  }

  const walletAddress = embedded.address.toLowerCase();

  // Prefer the wallet API id (used by signTypedData RPC), not the linked-account id.
  for await (const wallet of privy.wallets().list({
    user_id: userId,
    chain_type: "ethereum",
  })) {
    if (wallet.address?.toLowerCase() === walletAddress && wallet.id) {
      return { walletAddress, walletId: wallet.id };
    }
  }

  if (embedded.id) {
    return { walletAddress, walletId: embedded.id };
  }

  throw new Error(
    "Could not resolve Privy wallet ID for embedded wallet — check server-side wallet access in Privy dashboard"
  );
}

export async function authenticateRequest(
  accessToken: string
): Promise<AuthenticatedUser> {
  const userId = await verifyAccessToken(accessToken);
  const { walletAddress, walletId } = await resolveUserWallet(userId);
  return {
    userId,
    accessToken,
    walletAddress,
    walletId,
  };
}

/** Confirms Privy server credentials without exposing secrets. */
export async function checkPrivyCredentials(): Promise<{
  ok: boolean;
  appIdPrefix: string;
  secretLength: number;
  detail?: string;
}> {
  const env = loadEnv();
  try {
    const privy = getPrivyClient();
    await privy.users()._get("did:privy:healthcheck");
    return {
      ok: true,
      appIdPrefix: env.PRIVY_APP_ID.slice(0, 8),
      secretLength: env.PRIVY_APP_SECRET.length,
    };
  } catch (error) {
    const status =
      typeof error === "object" &&
      error !== null &&
      "status" in error &&
      typeof (error as { status?: unknown }).status === "number"
        ? (error as { status: number }).status
        : undefined;

    if (status === 404) {
      return {
        ok: true,
        appIdPrefix: env.PRIVY_APP_ID.slice(0, 8),
        secretLength: env.PRIVY_APP_SECRET.length,
      };
    }

    const message = error instanceof Error ? error.message : "Privy API check failed";
    return {
      ok: false,
      appIdPrefix: env.PRIVY_APP_ID.slice(0, 8),
      secretLength: env.PRIVY_APP_SECRET.length,
      detail: message.slice(0, 120),
    };
  }
}

export function buildAuthorizationContext(accessToken: string) {
  const env = loadEnv();

  if (env.PRIVY_USE_SERVER_AUTHORIZATION_KEY && env.PRIVY_AUTHORIZATION_PRIVATE_KEY) {
    const key = env.PRIVY_AUTHORIZATION_PRIVATE_KEY
      .replace(/^wallet-auth:/, "")
      .replace(/\s+/g, "");
    return { authorization_private_keys: [key] };
  }

  return { user_jwts: [accessToken] };
}
