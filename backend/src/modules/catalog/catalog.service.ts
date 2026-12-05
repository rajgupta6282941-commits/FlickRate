import {
  fetchFrameXtvHome,
  fetchFrameXtvSearch,
  fetchFrameXtvDetails,
} from './framextv.service.js';
import { tmdbGet } from '../../services/tmdb.service.js';

async function enrichItem(item: Record<string, any>): Promise<Record<string, any>> {
  if (!item || typeof item !== 'object') return item;
  const poster = item.poster || item.image || item.poster_path;
  if (poster && typeof poster === 'string' && poster.startsWith('http') && !poster.includes('undefined')) {
    return item;
  }
  try {
    const type = item.type === 'tv' ? 'tv' : 'movie';
    const query = item.title || item.name;
    if (!query) return item;
    const searchRes = await tmdbGet<{ results: Array<Record<string, any>> }>(`/search/${type}`, {
      query,
      ...(item.year ? { primary_release_year: item.year } : {}),
    });
    const match = searchRes.results?.[0];
    if (match) {
      const p = match.poster_path ? `https://image.tmdb.org/t/p/w500${match.poster_path}` : item.poster;
      const b = match.backdrop_path ? `https://image.tmdb.org/t/p/w1280${match.backdrop_path}` : item.backdrop;
      return {
        ...item,
        poster: p,
        backdrop: b,
        image: p,
      };
    }
  } catch (_) {}
  return item;
}

export async function getHomeCatalog() {
  try {
    const framextvData = await fetchFrameXtvHome();
    const hero = framextvData.hero ? await enrichItem(framextvData.hero) : {};
    const rails: Record<string, any> = {};
    if (framextvData.rails && typeof framextvData.rails === 'object') {
      for (const [railName, railObj] of Object.entries(framextvData.rails)) {
        if (railObj && typeof railObj === 'object' && Array.isArray((railObj as any).results)) {
          const enrichedResults = await Promise.all(
            ((railObj as any).results as Array<Record<string, any>>).map((item) => enrichItem(item))
          );
          rails[railName] = { ...(railObj as any), results: enrichedResults };
        } else {
          rails[railName] = railObj;
        }
      }
    }
    return { ...framextvData, hero, rails, source: 'framextv_enriched' };
  } catch (error) {
    const [movies, series] = await Promise.all([
      tmdbGet<Record<string, any>>('/trending/movie/week', {
        language: 'en-US',
      }),
      tmdbGet<Record<string, any>>('/trending/tv/week', { language: 'en-US' }),
    ]);
    return {
      success: true,
      hero: movies.results?.[0] ?? {},
      rails: {
        trending_movies: movies,
        popular_tv: series,
      },
      source: 'tmdb_fallback',
    };
  }
}

export async function searchCatalog(query: string) {
  try {
    const framextvData = await fetchFrameXtvSearch(query);
    if (framextvData && Array.isArray(framextvData.results)) {
      const enriched = await Promise.all(
        (framextvData.results as Array<Record<string, any>>).map((item) => enrichItem(item))
      );
      return { ...framextvData, results: enriched, source: 'framextv_enriched' };
    }
    return { ...framextvData, source: 'framextv' };
  } catch (error) {
    const tmdbData = await tmdbGet<Record<string, any>>('/search/multi', {
      query,
      include_adult: 'false',
      language: 'en-US',
    });
    return { ...tmdbData, source: 'tmdb_fallback' };
  }
}

export async function getCatalogDetails(id: string | number, type: string) {
  try {
    const framextvData = await fetchFrameXtvDetails(id, type);
    const enriched = await enrichItem(framextvData);
    return { ...enriched, source: 'framextv_enriched' };
  } catch (error) {
    const tmdbData = await tmdbGet<Record<string, any>>(`/${type}/${id}`, {
      append_to_response:
        'credits,videos,recommendations,similar,external_ids,keywords',
      language: 'en-US',
    });
    return { ...tmdbData, media_type: type, source: 'tmdb_fallback' };
  }
}
