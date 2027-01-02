import data from './samples.json';

export type BuyerRequest = {
  name: string;
  category: string;
  summary: string;
  kind: 'product' | 'service';
  minutes: number;
  radius: 1 | 2 | 5 | 10;
  index: number;
};

export const samples = data as readonly BuyerRequest[];
