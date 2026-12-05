import {
  fetchFrameXtvHome,
  fetchFrameXtvSearch,
  fetchFrameXtvDetails,
} from './framextv.service.js';
import { tmdbGet } from '../../services/tmdb.service.js';

export async function getHomeCatalog() {
  try {
    const framextvData = await fetchFrameXtvHome();
    return { ...framextvData, source: 'framextv' };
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
    return { ...framextvData, source: 'framextv' };
  } catch (error) {
    const tmdbData = await tmdbGet<Record<string, any>>(`/${type}/${id}`, {
      append_to_response:
        'credits,videos,recommendations,similar,external_ids,keywords',
      language: 'en-US',
    });
    return { ...tmdbData, media_type: type, source: 'tmdb_fallback' };
  }
}
