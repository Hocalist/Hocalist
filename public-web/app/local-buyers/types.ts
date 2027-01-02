export type BuyerRequest = {
  category: string;
  kind: 'product' | 'service';
  posted: number;
  radius: 1 | 2 | 5 | 10 | null;
};
