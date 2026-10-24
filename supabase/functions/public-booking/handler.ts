// Public booking API used by the booking web app (no login).
//
//   GET  /public-booking/business/:slug                      page data
//   GET  /public-booking/slots?slug&service_id&from&to[&staff_id]
//   POST /public-booking/book                                create a booking

import { sha256Hex } from '../_shared/bootstrap.ts';
import type { Rpc } from '../_shared/db.ts';
import { ApiError } from '../_shared/errors.ts';
import { clientIp, json, readJson, routeSegments } from '../_shared/http.ts';
import { normalizePhone } from '../_shared/phone.ts';
import { enforceRateLimits } from '../_shared/rate_limit.ts';
import { bookingRequest, parse, slotsQuery, slug } from '../_shared/validation.ts';

export interface PublicBookingDeps {
  rpc: Rpc;
  publicBookingUrl: string;
}

interface BusinessPage {
  business: { id: string; country_code: string; accepting_bookings: boolean };
}

interface BookingResult {
  appointment: Record<string, unknown>;
  manage_token: string;
}

export function createPublicBookingHandler(deps: PublicBookingDeps) {
  return async (req: Request): Promise<Response> => {
    const [route, param] = routeSegments(req, 'public-booking');
    const ip = clientIp(req);

    if (req.method === 'GET' && route === 'business' && param) {
      await enforceRateLimits(deps.rpc, [ip ? { key: `read:${ip}`, max: 120, windowSeconds: 60 } : null]);
      const page = await deps.rpc<BusinessPage | null>('public_get_business', { p_slug: parse(slug, param) });
      if (!page) throw new ApiError(404, 'business_not_found');
      return json(page, 200, { 'Cache-Control': 'public, max-age=30' });
    }

    if (req.method === 'GET' && route === 'slots') {
      const query = parse(slotsQuery, Object.fromEntries(new URL(req.url).searchParams));
      await enforceRateLimits(deps.rpc, [ip ? { key: `read:${ip}`, max: 120, windowSeconds: 60 } : null]);
      const slots = await deps.rpc<unknown[]>('public_get_slots', {
        p_slug: query.slug,
        p_service_id: query.service_id,
        p_from: query.from,
        p_to: query.to,
        p_staff_id: query.staff_id ?? null,
      });
      return json({ slots: slots ?? [] });
    }

    if (req.method === 'POST' && route === 'book') {
      const body = parse(bookingRequest, await readJson(req));
      if (body.website) throw new ApiError(400, 'invalid_request');

      const page = await deps.rpc<BusinessPage | null>('public_get_business', { p_slug: body.slug });
      if (!page) throw new ApiError(404, 'business_not_found');

      const phone = body.phone ? normalizePhone(body.phone, page.business.country_code) : null;
      if (body.phone && !phone) throw new ApiError(400, 'invalid_phone', 'Please check the phone number.');

      await enforceRateLimits(deps.rpc, [
        ip ? { key: `book:ip:${ip}`, max: 10, windowSeconds: 600 } : null,
        phone ? { key: `book:phone:${(await sha256Hex(phone)).slice(0, 32)}`, max: 5, windowSeconds: 3600 } : null,
      ]);

      const result = await deps.rpc<BookingResult>('public_create_booking', {
        p_slug: body.slug,
        p_service_id: body.service_id,
        p_start_at: body.start_at,
        p_full_name: body.full_name,
        p_phone: phone,
        p_email: body.email ?? null,
        p_channel: body.channel,
        p_language: body.language ?? null,
        p_staff_id: body.staff_id ?? null,
        p_note: body.note ?? null,
      });
      return json(
        {
          appointment: result.appointment,
          manage_token: result.manage_token,
          manage_url: `${deps.publicBookingUrl}/m/${result.manage_token}`,
        },
        201,
      );
    }

    throw new ApiError(404, 'not_found');
  };
}
