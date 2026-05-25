import { z } from "zod";

export const openTradeSchema = z.object({
  asset: z.string().min(1).transform((v) => v.toUpperCase()),
  direction: z.enum(["long", "short", "LONG", "SHORT"]).transform((v) => v.toLowerCase() as "long" | "short"),
  leverage: z.coerce.number().int().positive(),
  betAmount: z.coerce.number().positive(),
  markPrice: z.coerce.number().positive().optional(),
  dryRun: z.boolean().optional().default(false),
});

export const addToPositionSchema = z.object({
  additionalBetAmount: z.coerce.number().positive(),
  markPrice: z.coerce.number().positive().optional(),
  dryRun: z.boolean().optional().default(false),
});

export const closePositionSchema = z.object({
  markPrice: z.coerce.number().positive().optional(),
  dryRun: z.boolean().optional().default(false),
});

export const sellHalfSchema = z.object({
  markPrice: z.coerce.number().positive().optional(),
  dryRun: z.boolean().optional().default(false),
});

export const signatureSchema = z.object({
  r: z.string().regex(/^0x[0-9a-fA-F]{64}$/),
  s: z.string().regex(/^0x[0-9a-fA-F]{64}$/),
  v: z.union([z.literal(27), z.literal(28)]),
});

export const submitPreparedOpenTradeSchema = z.object({
  requestId: z.string().min(1),
  signatures: z.array(signatureSchema).length(2),
});

export const submitPreparedSingleActionSchema = z.object({
  requestId: z.string().min(1),
  signature: signatureSchema,
});

export type OpenTradeInput = z.infer<typeof openTradeSchema>;
export type AddToPositionInput = z.infer<typeof addToPositionSchema>;
export type ClosePositionInput = z.infer<typeof closePositionSchema>;
export type SellHalfInput = z.infer<typeof sellHalfSchema>;
export type SubmitPreparedOpenTradeInput = z.infer<typeof submitPreparedOpenTradeSchema>;
export type SubmitPreparedSingleActionInput = z.infer<typeof submitPreparedSingleActionSchema>;
