export interface CatalogItem {
  id: string | number;
  title: string;
  type: string;
  rating?: string | number;
  image?: string;
  poster?: string;
  backdrop?: string;
  year?: string;
  overview?: string;
  [key: string]: unknown;
}
