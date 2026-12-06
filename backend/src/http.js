import { z } from 'zod';

export class HttpError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

export function parse(schema, value) {
  const result = schema.safeParse(value);
  if (!result.success) throw new HttpError(400, 'INVALID_INPUT', result.error.issues[0].message);
  return result.data;
}

export const integerId = z.coerce.number().int().positive().max(2147483647);
export const journeyId = z.uuid();
export const preference = z.enum(['fastest','cheapest','transfers']);
export const departure = z.iso.datetime({offset:true});
export const searchSchema = z.object({
  originId: z.number().int().positive().max(2147483647),
  destinationId: z.number().int().positive().max(2147483647),
  preference: preference.default('fastest'),
  departAt: departure.optional()
});

export function parseBudget(value) {
  if (typeof value !== 'string' || !/^\d{1,7}(\.\d{1,2})?$/.test(value.trim())) {
    throw new HttpError(400, 'INVALID_BUDGET', 'Enter a PKR amount with up to two decimal places.');
  }
  const [whole, fraction = ''] = value.trim().split('.');
  const paisa = Number(whole) * 100 + Number(fraction.padEnd(2, '0'));
  if (paisa <= 0 || paisa > 100000000) {
    throw new HttpError(400, 'INVALID_BUDGET', 'Enter a budget between PKR 0.01 and PKR 1,000,000.');
  }
  return paisa;
}

export function money(paisa) {
  return 'PKR ' + (paisa / 100).toLocaleString('en-PK', { maximumFractionDigits: 2 });
}
