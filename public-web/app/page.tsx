import ApprovedHome from './ApprovedHome';
import MobileHome from './MobileHome';

export const metadata = {
 title: {absolute:'Hocalist — Let local sellers come to you'},
 description:'Post a product or service request, set your budget and compare local offers. Earn rewards from eligible offers after your purchase is confirmed.',
};

export default function HomePage() {
  return <><MobileHome /><ApprovedHome /></>;
}
