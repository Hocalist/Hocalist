'use client';
import { useEffect, useRef, type CSSProperties } from 'react';
import { mountMobileHome } from './mobile-home';
import SellerTour from './SellerTour';
import './mobile-home.css';
import './seller-tour.css';

export default function MobileHome() {
  const root = useRef<HTMLElement>(null);
  useEffect(() => {
    if (root.current) return mountMobileHome(root.current);
  }, []);
  return (
  <main id="mobile-home" ref={root}>
    <header className="hero">
      <div className="masthead">
        <div className="brand"><img src="/mobile-home/hero.webp" alt="Hocalist" /></div>
        <button className="hit menu" aria-label="Menu" data-info="menu"></button>
        <a className="hit login" href="/dashboard">Log in</a>
      </div>
      <h1 className="headline">What if the deals <em>came to you?</em></h1>
      <p className="description">Set your budget. Let local sellers compete for your business.</p>
      <div className="actions" role="group" aria-label="Choose your view">
        <button type="button" className="hit" aria-pressed="true">I’m a buyer</button>
        <button type="button" className="hit sell" aria-pressed="false" aria-haspopup="dialog" aria-controls="seller-tour">I’m a seller</button>
      </div>
      <div className="scene">
        <img src="/mobile-home/hero.webp" alt="City bike request" />
        <span className="budget-label">Budget $150–$350</span>
      </div>
    </header>
    <section className="budget-card" aria-label="City bike request">
      <div className="budget-row"><label htmlFor="budget">Your bike budget</label><output htmlFor="budget" id="amount">$150–$350</output></div>
      <div className="controls">
        <p className="hint">Set the most you’d pay for the bike.</p>
        <input type="range" min="300" max="350" step="5" defaultValue="350" id="budget" aria-label="Maximum bike budget" />
        <div className="limits">
          <button data-limit="300" aria-pressed="false">$300</button>
          <button data-limit="325" aria-pressed="false">$325</button>
          <button data-limit="350" aria-pressed="true">$350</button>
        </div>
        <button className="primary" id="send">Send sample request ↗</button>
        <p className="sample-label">Try a sample request. No account needed.</p>
      </div>
    </section>
    <section className="matches" hidden aria-label="Offers within your budget">
      <h2 className="pitch">Sellers compete<br />for <em>your budget.</em></h2>
      <div className="offer-heading"><h2 id="count">3 offers received</h2><button id="change">Edit budget</button></div>
      <button className="offer maya" data-name="Maya" aria-pressed="false"><span className="art portrait"></span><span className="info"><strong>Maya</strong><small>I’ll include a free helmet</small></span><b>$180</b></button>
      <button className="offer luis" data-name="Luis" aria-pressed="false"><span className="art portrait"></span><span className="info"><strong>Luis</strong><small>I can deliver today</small></span><b>$295</b></button>
      <button className="offer dan" data-name="Dan" aria-pressed="false"><span className="art portrait"></span><span className="info"><strong>Dan</strong><small>Needs repairs. Pickup only.</small></span><b>$350</b></button>
      <div className="cash-cue">
        <span className="art coin" aria-hidden="true"></span>
        <span>Buy from one seller. Earn rewards from every eligible offer.</span>
      </div>
      <button className="primary" id="continue" disabled>Choose an offer to continue</button>
    </section>
    <section id="rewards" className="reward" aria-label="How rewards work" hidden>
      <h2 className="title">Meet <em id="meet-name"></em></h2>
      <div className="receipt" aria-live="polite">
        <span className="art bike" aria-hidden="true"></span>
        <div className="receipt-copy"><strong id="receipt">Choose a seller</strong><small id="price">Tap an offer below</small></div>
      </div>
      <div className="sellers" role="group" aria-label="Choose a seller">
        <button className="seller" data-name="Maya" aria-pressed="false"><span className="art portrait"></span><strong>Maya</strong><small>$180</small><span className="art coin"></span></button>
        <button className="seller" data-name="Luis" aria-pressed="false"><span className="art portrait"></span><strong>Luis</strong><small>$295</small><span className="art coin"></span></button>
        <button className="seller" data-name="Dan" aria-pressed="false"><span className="art portrait"></span><strong>Dan</strong><small>$350</small><span className="art coin"></span></button>
      </div>
      <button className="change-seller" id="change-seller">Choose a different seller</button>
      <section className="meetup" id="schedule" aria-label="Sample meetup">
          <h2>Plan your meetup</h2>
          <p>Agree on a public place and a time with <span className="seller-name"></span>.</p>
          <div className="place"><span className="marker" aria-hidden="true"></span>Orlando Public Library</div>
          <div className="slots" role="group" aria-label="Meetup time">
            <button className="slot" aria-pressed="false" data-time="Today at 4 PM">Today<span>4 PM</span></button>
            <button className="slot" aria-pressed="false" data-time="Tomorrow at 10 AM">Tomorrow<span>10 AM</span></button>
          </div>
          <button className="primary" id="propose" disabled>Choose a time</button>
      </section>
      <section className="meetup" id="pin-stage" hidden tabIndex={-1} aria-labelledby="purchase-heading">
        <div className="accepted" role="status">✓ <span className="seller-name"></span> confirmed your meetup
          <div className="accepted-time" id="meet-time"></div>
        </div>
        <div id="pin-entry">
          <h2 id="purchase-heading">Confirm your purchase</h2>
          <p>Share your PIN with <span className="seller-name"></span> only after you’ve paid and received the bike. The seller enters it to confirm the sale.</p>
          <div id="digits" aria-label="Sample PIN">
            <span style={{ '--order': 0 } as CSSProperties}>4</span><span style={{ '--order': 1 } as CSSProperties}>8</span><span style={{ '--order': 2 } as CSSProperties}>2</span><span style={{ '--order': 3 } as CSSProperties}>1</span><span style={{ '--order': 4 } as CSSProperties}>6</span>
          </div>
          <p className="pin-label">Sample PIN</p>
          <button className="primary" id="confirm">Let the seller enter the PIN</button>
        </div>
        <div className="confirmed" id="confirmed" hidden role="status"><span className="check">✓</span>Purchase confirmed by PIN</div>
      </section>
      <h2 className="reward-rule">Once the seller confirms your purchase with the PIN, you earn rewards from every eligible offer.</h2>
      <div id="reward-result" hidden>
      <div className="arrows" aria-hidden="true"><span>↘<i className="art coin"></i></span><span>↓<i className="art coin"></i></span><span>↙<i className="art coin"></i></span></div>
      <button type="button" className="counter" aria-label="Replay sample reward animation" disabled>
        <span className="counter-label">Sample cash rewards</span>
        <strong id="result" aria-hidden="true">$0.00</strong>
        <span className="counter-track" aria-hidden="true"><span className="counter-fill"></span></span>
        <span id="status" aria-live="polite">From all three eligible offers</span>
        <span className="counter-repeat" aria-hidden="true">↻ Tap to replay</span>
      </button>
      <a id="download-app" href="/download/android" download>Download Hocalist for Android</a>
      </div>
      <button className="primary" id="explore-local" hidden>Meet local sellers ↓</button>
    </section>
    <section id="local" aria-labelledby="local-title">
      <h2 id="local-title" tabIndex={-1}>Meet the sellers in your neighborhood.</h2>
      <p>Find products and services from your neighbors and local businesses.</p>
      <div className="map">
        <div className="streets" role="group" aria-label="Sample map of Orlando">
          <div className="range-ring"></div>
          <span className="origin" aria-hidden="true"></span>
          <span className="map-label">Orlando</span>
          <span id="nearby-count" role="status"></span>
        </div>
        <div className="radius-box">
          <label htmlFor="radius">Search radius <span id="distance"></span></label>
          <input id="radius" type="range" min="1" max="10" defaultValue="5" />
          <div className="endpoints"><span>1 mi</span><span>10 mi</span></div>
        </div>
      </div>
      <div className="shops" role="group" aria-label="Nearby sellers"></div>
      <button className="primary" id="open-shop"></button>
      <section aria-labelledby="faq-title">
        <h2 className="guide-title" id="faq-title">Frequently asked questions</h2>
        <div className="questions">
          <details>
            <summary>How do I find local sellers?</summary>
            <p>Post what you need, your budget and your general area. Nearby sellers can send you offers. Compare their prices, pickup options and what’s included.</p>
          </details>
          <details>
            <summary>Do I have to accept an offer?</summary>
            <p>No. You can ask questions in chat and choose the offer that works for you, or pass on all of them.</p>
          </details>
          <details>
            <summary>How do I earn rewards?</summary>
            <p>Think of each offer as an ad for something you asked for. Chat with sellers and choose one to meet.</p>
            <p>After you pay and receive the item or service, share your PIN so the seller can confirm the purchase in Hocalist.</p>
            <p>You can earn rewards from every seller you chatted with about that request, even if you bought from someone else. <strong>Each seller must have paid a targeting fee that qualifies for rewards.</strong></p>
          </details>
          <details>
            <summary>How does Hocalist compare with traditional marketplaces?</summary>
            <p><strong>Spend less time searching.</strong> On a traditional marketplace, you can scroll through dozens of listings and still miss the right price or timing. On Hocalist, you post what you need, when you need it and your budget. Sellers compete for your business by sending offers directly to you.</p>
            <p><strong>Compare more than price.</strong> You might get a lower price, faster service, a longer warranty or more flexible returns. Each seller decides what to offer.</p>
            <p><strong>Buy from one seller and earn from eligible offers.</strong> Once the seller confirms your purchase with the PIN, you can earn rewards from every seller you chatted with about that request who paid a qualifying targeting fee.</p>
          </details>
          <details>
            <summary>What if our plans change?</summary>
            <p>Use Meetups to propose a new time or cancel. Both of you need to agree to a new time.</p>
          </details>
        </div>
      </section>
      <section id="comparison" aria-label="Compare shopping experiences">
        <div id="market-search">
          <div className="market-label">Traditional marketplace</div>
          <h2>Still looking for a deal?</h2>
          <div className="search-pills"><span><i className="lens" aria-hidden="true"></i>City bike</span><span>Up to $300</span></div>
          <div className="listing-window">
            <ul className="listings" tabIndex={0} aria-label="Sample bike listings"></ul>
          </div>
          <p className="scroll-cue">Scroll for more listings ↓</p>
          <button id="bring-deals" className="primary">Bring the deals to me →</button>
        </div>
        <div id="market-request" hidden>
          <div className="market-brand">Hocalist</div>
          <h2 tabIndex={-1}><span style={{ '--word': 0 } as CSSProperties}>Let</span> <span style={{ '--word': 1 } as CSSProperties}>sellers</span> <span style={{ '--word': 2 } as CSSProperties}>come</span> <span style={{ '--word': 3 } as CSSProperties}>to</span> <span style={{ '--word': 4 } as CSSProperties}>you.</span></h2>
          <div className="receipt request-preview">
            <span className="art bike" aria-hidden="true"></span>
            <div className="receipt-copy"><strong>City bike</strong><small>My budget: $300</small><small className="posted">✓ Sample request posted</small></div>
          </div>
          <div className="offer-total" role="status">2 offers received</div>
          <div className="sample-offer" data-name="Maya">
            <span className="art portrait"></span><span className="info"><strong>Maya</strong><small>Free helmet included</small></span><b>$180</b>
          </div>
          <div className="sample-offer" data-name="Luis">
            <span className="art portrait"></span><span className="info"><strong>Luis</strong><small>I can deliver today</small></span><b>$295</b>
          </div>
          <div className="cash-cue"><span className="art coin" aria-hidden="true"></span>Earn rewards from eligible offers after PIN confirmation.</div>
          <button id="compare-offers" className="primary">Compare offers →</button>
          <button className="change-seller" id="back-search">Back to listings</button>
        </div>
      </section>
      <section id="buyer-story" aria-label="How Hocalist works for buyers">
        <div className="story-track">
          <div><article className="story-card">
            <ul className="categories">
              <li>Tech</li>
              <li>Furniture</li>
              <li>Repairs</li>
              <li>Cleaning</li>
            </ul>
            <h3>What do you need?</h3>
            <p>From a new sofa to a helping hand, post the product or service you want and set your budget.</p>
          </article></div>
          <div><article className="story-card">
            <div className="story-visual" aria-hidden="true">
              <img className="mower" src="/mobile-home/mower.webp" alt="" />
              <span className="story-tag">Today<strong>$60</strong></span>
            </div>
            <h3>Need your lawn mowed today?</h3>
            <p>Post the size of your yard, when you need it mowed and what you’re willing to pay.</p>
          </article></div>
          <div><article className="story-card">
            <div className="story-visual" aria-hidden="true">
              <span className="art portrait"></span><span data-name="Luis"><span className="art portrait"></span></span><span data-name="Dan"><span className="art portrait"></span></span>
            </div>
            <h3>Let the deals come to you.</h3>
            <p>Local lawn care providers can send you a price and tell you when they’re available.</p>
          </article></div>
          <div><article className="story-card">
            <div className="story-visual" aria-hidden="true">
              <div className="price-pair" data-name="Maya"><span className="art portrait"></span>Maya<b>$40</b></div>
              <div className="price-pair" data-name="Luis"><span className="art portrait"></span>Luis<b>$55</b></div>
            </div>
            <h3>Sellers compete for your business.</h3>
            <p>Maya offers mowing for $40. Luis includes edging for $55. Both come in under your $60 budget.</p>
          </article></div>
          <div><article className="story-card">
            <div className="story-visual" aria-hidden="true">
              <span className="art coin"></span><span className="art coin"></span><span className="art coin"></span>
            </div>
            <h3>What if ads paid you?</h3>
            <p>Once the work is done and the seller confirms your purchase with the PIN, you earn rewards from every eligible offer.</p>
          </article></div>
        </div>
      </section>
      <section id="join" aria-labelledby="join-title">
        <div className="roles" role="group" aria-label="Choose how to use Hocalist">
          <button type="button" data-role="buyer" aria-pressed="true">I’m a buyer</button>
          <button type="button" data-role="seller" aria-pressed="false">I’m a seller</button>
        </div>
        <div aria-live="polite">
          <h2 id="join-title">Ready for your first deal?</h2>
          <p id="join-copy">Post what you need and set your budget. Let local sellers come to you.</p>
        </div>
        <div className="examples" role="group" aria-label="Choose a sample request">
          <button type="button" aria-pressed="true">Bike</button>
          <button type="button" aria-pressed="false">Headphones</button>
          <button type="button" aria-pressed="false">Lawn care</button>
        </div>
        <div className="deal-motion" aria-live="polite" aria-atomic="true">
          <div className="deal-picture" aria-hidden="true">
            <span className="bike"></span>
            <span className="headphones" hidden></span>
            <span className="mower" hidden></span>
          </div>
          <div className="deal-bubble first" data-name="Maya"><span className="art portrait"></span><span>Maya</span><b>$180</b></div>
          <div className="deal-bubble second" data-name="Luis"><span className="art portrait"></span><span>Luis</span><b>$295</b></div>
          <span className="spark" aria-hidden="true">✦</span><span className="spark" aria-hidden="true">✦</span>
        </div>
        <a className="primary" id="join-account" href="/dashboard?role=buyer">Create account <span aria-hidden="true">→</span></a>
        <a className="primary" href="/download/android" download>Download for Android <span aria-hidden="true">↓</span></a>
      </section>
      <div className="guide-actions" hidden>
        <button className="replay-map change-seller">Back to rewards ↑</button>
      </div>
    </section>
  <SellerTour />
  <dialog id="shop-view" aria-labelledby="shop-name">
    <button className="close" aria-label="Close seller details">×</button>
    <div id="shop-photo"></div>
    <h2 id="shop-name"></h2>
    <p id="shop-type"></p>
    <div id="shop-items"></div>
    <a className="primary" href="/dashboard?role=buyer">Create account</a>
  </dialog>
  <dialog aria-labelledby="dialog-title">
    <button className="close" aria-label="Close">×</button>
    <h2 id="dialog-title">Hocalist</h2>
    <nav className="menu-items" aria-label="Primary navigation">
      <a href="/how-it-works">How it works</a>
      <a href="/local-buyers">Find Local Buyers</a>
      <a href="#buyer-story">What can I find?</a>
      <a href="#join" data-sellers="">For sellers</a>
      <a href="/pricing">Seller plans</a>
      <a href="/blog">Blog</a>
      <a href="/dashboard">Log in / Sign up</a>
      <a href="/download">App updates</a>
    </nav>
  </dialog>
  <footer className="site-links">
    <a href="/support">Help &amp; support</a><a href="/safety">Safety guidance</a>
    <a href="/terms">Terms</a><a href="/privacy">Privacy</a>
    <a href="/refund-cancellation">Refund &amp; cancellation</a><a href="/legal">Legal</a>
    <a href="/billing">Seller billing</a><a href="/download">App updates</a>
  </footer>
  </main>
  );
}
