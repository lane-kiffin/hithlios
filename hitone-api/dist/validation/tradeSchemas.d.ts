import { z } from "zod";
export declare const openTradeSchema: z.ZodObject<{
    asset: z.ZodEffects<z.ZodString, string, string>;
    direction: z.ZodEffects<z.ZodEnum<["long", "short", "LONG", "SHORT"]>, "long" | "short", "long" | "short" | "LONG" | "SHORT">;
    leverage: z.ZodNumber;
    betAmount: z.ZodNumber;
    markPrice: z.ZodOptional<z.ZodNumber>;
    dryRun: z.ZodDefault<z.ZodOptional<z.ZodBoolean>>;
}, "strip", z.ZodTypeAny, {
    asset: string;
    leverage: number;
    dryRun: boolean;
    direction: "long" | "short";
    betAmount: number;
    markPrice?: number | undefined;
}, {
    asset: string;
    leverage: number;
    direction: "long" | "short" | "LONG" | "SHORT";
    betAmount: number;
    dryRun?: boolean | undefined;
    markPrice?: number | undefined;
}>;
export declare const addToPositionSchema: z.ZodObject<{
    additionalBetAmount: z.ZodNumber;
    markPrice: z.ZodOptional<z.ZodNumber>;
    dryRun: z.ZodDefault<z.ZodOptional<z.ZodBoolean>>;
}, "strip", z.ZodTypeAny, {
    dryRun: boolean;
    additionalBetAmount: number;
    markPrice?: number | undefined;
}, {
    additionalBetAmount: number;
    dryRun?: boolean | undefined;
    markPrice?: number | undefined;
}>;
export declare const closePositionSchema: z.ZodObject<{
    markPrice: z.ZodOptional<z.ZodNumber>;
    dryRun: z.ZodDefault<z.ZodOptional<z.ZodBoolean>>;
}, "strip", z.ZodTypeAny, {
    dryRun: boolean;
    markPrice?: number | undefined;
}, {
    dryRun?: boolean | undefined;
    markPrice?: number | undefined;
}>;
export declare const sellHalfSchema: z.ZodObject<{
    markPrice: z.ZodOptional<z.ZodNumber>;
    dryRun: z.ZodDefault<z.ZodOptional<z.ZodBoolean>>;
}, "strip", z.ZodTypeAny, {
    dryRun: boolean;
    markPrice?: number | undefined;
}, {
    dryRun?: boolean | undefined;
    markPrice?: number | undefined;
}>;
export declare const signatureSchema: z.ZodObject<{
    r: z.ZodString;
    s: z.ZodString;
    v: z.ZodUnion<[z.ZodLiteral<27>, z.ZodLiteral<28>]>;
}, "strip", z.ZodTypeAny, {
    r: string;
    s: string;
    v: 27 | 28;
}, {
    r: string;
    s: string;
    v: 27 | 28;
}>;
export declare const submitPreparedOpenTradeSchema: z.ZodObject<{
    requestId: z.ZodString;
    signatures: z.ZodArray<z.ZodObject<{
        r: z.ZodString;
        s: z.ZodString;
        v: z.ZodUnion<[z.ZodLiteral<27>, z.ZodLiteral<28>]>;
    }, "strip", z.ZodTypeAny, {
        r: string;
        s: string;
        v: 27 | 28;
    }, {
        r: string;
        s: string;
        v: 27 | 28;
    }>, "many">;
}, "strip", z.ZodTypeAny, {
    requestId: string;
    signatures: {
        r: string;
        s: string;
        v: 27 | 28;
    }[];
}, {
    requestId: string;
    signatures: {
        r: string;
        s: string;
        v: 27 | 28;
    }[];
}>;
export declare const submitPreparedSingleActionSchema: z.ZodObject<{
    requestId: z.ZodString;
    signature: z.ZodObject<{
        r: z.ZodString;
        s: z.ZodString;
        v: z.ZodUnion<[z.ZodLiteral<27>, z.ZodLiteral<28>]>;
    }, "strip", z.ZodTypeAny, {
        r: string;
        s: string;
        v: 27 | 28;
    }, {
        r: string;
        s: string;
        v: 27 | 28;
    }>;
}, "strip", z.ZodTypeAny, {
    requestId: string;
    signature: {
        r: string;
        s: string;
        v: 27 | 28;
    };
}, {
    requestId: string;
    signature: {
        r: string;
        s: string;
        v: 27 | 28;
    };
}>;
export type OpenTradeInput = z.infer<typeof openTradeSchema>;
export type AddToPositionInput = z.infer<typeof addToPositionSchema>;
export type ClosePositionInput = z.infer<typeof closePositionSchema>;
export type SellHalfInput = z.infer<typeof sellHalfSchema>;
export type SubmitPreparedOpenTradeInput = z.infer<typeof submitPreparedOpenTradeSchema>;
export type SubmitPreparedSingleActionInput = z.infer<typeof submitPreparedSingleActionSchema>;
