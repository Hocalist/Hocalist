export default function SellerTour() {
  return (
    <>
  <dialog id="seller-tour" aria-label="Hocalist seller demo">
    <div className="masthead">
      <button type="button" className="brand" aria-label="Back to home"><img src="/mobile-home/hero.webp" alt="Hocalist" /></button>
      <button type="button" className="hit menu" aria-label="Menu" aria-haspopup="dialog" aria-controls="seller-menu"></button>
      <a className="hit login" href="/dashboard?role=seller">Log in</a>
    </div>
    <header className="seller-intro">
      <h1 id="seller-title" className="headline">Find buyers <em>near you.</em></h1>
      <p className="description">Stop paying for likes. <strong>Invest in leads.</strong><br />Build your business, not your view count.</p>
      <div className="actions" role="group" aria-label="Choose your view">
        <button type="button" className="hit" id="buyer-home" aria-pressed="false">I’m a buyer</button>
        <button type="button" className="hit sell" aria-pressed="true">I’m a seller</button>
      </div>
    </header>
    <section id="seller-requests" aria-label="Nearby buyer requests">
      <div className="buyer-wheel" tabIndex={0} role="group" aria-roledescription="carousel" aria-label="Nearby sample buyers">
      <article className="lead-card">
        <div className="lead-person" aria-live="polite" aria-atomic="true">
          <span className="art portrait"></span>
          <div><strong className="lead-name"></strong><small className="lead-distance"></small></div>
          <span className="timing"></span>
        </div>
        <div className="lead-picture" aria-hidden="true">
          <div className="deal-picture"><span></span></div>
          <span className="spark">✦</span><span className="spark">✦</span>
        </div>
        <div className="lead-title"><h2></h2><strong></strong></div>
        <p className="lead-request"></p>
        <details className="seller-insights">
          <summary><span><span className="lead-name"></span>’s purchase history</span></summary>
        <div className="insight-body">
          <div className="history-grid">
            <div className="history-ring">
              <svg viewBox="0 0 100 100" aria-hidden="true"><circle cx="50" cy="50" r="45"/><circle className="progress" cx="50" cy="50" r="45" pathLength={100}/></svg>
              <b></b>
            </div>
            <p><strong></strong>closed requests led to a purchase.</p>
          </div>
          <div className="history-rows">
            <span><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 4h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9l-5 4v-4a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z M7 9h10M7 13h6"/></svg><span><b></b> reviews left</span></span>
            <span><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16l1 14H3L4 7ZM8 10V7a4 4 0 0 1 8 0v3"/></svg><span>Last purchase · <b></b></span></span>
          </div>
          <p className="limited-history" hidden>This buyer hasn’t closed enough requests to show a purchase history yet.</p>
        </div>
        </details>
        <div className="offer-controls">
          <p className="offer-message"></p>
          <label htmlFor="offer-price">Your offer <output id="offer-amount" htmlFor="offer-price"></output></label>
          <input type="range" id="offer-price" step="1" defaultValue="280" />
        </div>
        <a className="primary" id="send-offer" href="/dashboard?role=seller">Send a free offer →</a>
      </article>
      </div>
      <div className="buyer-dots" aria-hidden="true"></div>
      <p className="sample-note">Sample request</p>
    </section>
    <section id="seller-growth" className="seller-section" aria-labelledby="growth-title">
      <h2 id="growth-title">Grow by <em>word of mouth.</em></h2>
      <p>Hocalist is built for sellers who want to grow. Meet local buyers ready to make a deal and give them a reason to tell their neighbors.</p>
      <div className="topic-tabs" role="tablist" aria-label="Seller topics">
        <button type="button" role="tab" id="tab-fees" aria-selected="true" aria-controls="answer-fees">Fees</button>
        <button type="button" role="tab" id="tab-paid" aria-selected="false" aria-controls="answer-paid" tabIndex={-1}>Getting paid</button>
        <button type="button" role="tab" id="tab-compare" aria-selected="false" aria-controls="answer-compare" tabIndex={-1}>Compare</button>
        <button type="button" role="tab" id="tab-protection" aria-selected="false" aria-controls="answer-protection" tabIndex={-1}>Protection</button>
      </div>
      <div className="topic-answer" id="answer-fees" role="tabpanel" aria-labelledby="tab-fees" tabIndex={0}>
        <h3>What does it cost to reach a buyer?</h3>
        <p className="fee-intro">Sending an offer is free.</p>
        <p>Every plan includes complimentary leads. Paid targeting starts at <strong>$1.60</strong> on Elite with a $40+ wallet top-up for budgets up to $100.</p>
        <button type="button" id="compare-fees" aria-haspopup="dialog" aria-controls="fee-guide">Compare fees by plan →</button>
      </div>
      <div className="topic-answer" id="answer-paid" role="tabpanel" aria-labelledby="tab-paid" tabIndex={0} hidden>
          <h3>How do I get paid?</h3>
          <p>Arrange payment directly with the buyer. With Pro or Elite, you can also add a Stripe, PayPal or Square checkout link to a fixed-price listing or send an invoice after the buyer accepts your offer.</p>
          <p>For an invoice, the buyer accepts it and you both confirm the meetup before checkout.</p>
      </div>
      <div className="topic-answer" id="answer-compare" role="tabpanel" aria-labelledby="tab-compare" tabIndex={0} hidden>
        <h3 style={{textWrap:"balance"}}>Hocalist vs. traditional platforms</h3>
        <dl className="comparison">
          <div>
            <dt>Social ads</dt>
            <dd>Some ads charge for views or impressions. At $20 a day, a 31-day budget adds up to <strong>$620</strong>.</dd>
          </div>
          <div>
            <dt>Lead platforms</dt>
            <dd>In online forums, sellers report paying <strong>$20 or more per lead</strong> with no guarantee of a booking.</dd>
          </div>
          <div className="local-request">
            <dt>Hocalist seller benefits</dt>
            <dd>
              <ul role="list">
                <li><strong>Send offers for $0.</strong> See local requests and budgets first.</li>
                <li><strong>Complimentary leads each month</strong> for budgets up to $100. Pro includes 10 and Elite includes 20.</li>
                <li><strong>Paid leads from $1.60</strong> on Elite with a $40+ wallet top-up and a buyer budget up to $100.</li>
                <li><strong>Pay only for qualifying interactions.</strong> Fees depend on your plan, the buyer’s budget and whether you reply, confirm or win the sale.</li>
                <li><strong>Withdrawal protection.</strong> Pro and Elite sellers can withdraw eligible offers without a targeting fee.</li>
              </ul>
            </dd>
          </div>
        </dl>
      </div>
      <div className="topic-answer" id="answer-protection" role="tabpanel" aria-labelledby="tab-protection" tabIndex={0} hidden>
          <h3>How does Hocalist protect me if a deal falls through?</h3>
          <p>Pro and Elite sellers can withdraw eligible offers before both parties confirm the meetup and before checkout begins. For paid offers, protection lasts 24 hours from your first reply or confirmation. A protected withdrawal waives the targeting fee.</p>
      </div>
      <img src="/mobile-home/seller-word-of-mouth.webp" alt="A lawn care seller talking with a customer beside a freshly mowed lawn" width="1672" height="940" loading="lazy" />
    </section>
      <div className="match-pitch withdrawal-pitch">
        <h2>Deal feels <em>off?</em></h2>
        <p>With <strong>withdrawal protection</strong>, Pro and Elite sellers can withdraw eligible offers without paying the fee.</p>
      </div>
      <section className="seller-section" id="store-demo" aria-labelledby="store-title">
        <h2 id="store-title">Open your <em>own store.</em></h2>
        <p>Show buyers what you sell and what you do.</p>
        <div className="shop-window">
          <img src="/mobile-home/shop-window.webp" alt="Luis’s Home Decor, Orlando, FL" width="960" height="960" loading="lazy" />
          <div className="store-feature">
            <img src="/mobile-home/chair.webp" alt="" />
            <strong className="price">$180</strong>
          </div>
        </div>
        <div className="store-counter">
          <h3 id="store-name" aria-live="polite" aria-atomic="true">Lounge chair</h3>
          <div className="store-options" role="group" aria-label="Choose a featured item">
            <button type="button" aria-pressed="true" data-name="Lounge chair" data-price="$180">
              <img src="/mobile-home/chair.webp" alt="" />Chair
            </button>
            <button type="button" aria-pressed="false" data-name="Table lamp" data-price="$45">
              <img src="/mobile-home/lamp.webp" alt="" />Lamp
            </button>
            <button type="button" aria-pressed="false" data-name="Side table" data-price="$85">
              <img src="/mobile-home/table.webp" alt="" />Table
            </button>
          </div>
          <button type="button" className="primary" id="preview-store" aria-haspopup="dialog" aria-controls="store-preview">Preview my store →</button>
        </div>
      </section>
      <section className="seller-section" id="payment-demo" aria-labelledby="payment-title">
        <h2 id="payment-title">Your link, <em>your checkout.</em></h2>
        <p>With Pro or Elite, create a payment link with your provider and paste it into your fixed-price Hocalist listing.</p>
        <div className="payment-card">
          <div className="providers" role="group" aria-label="Preview a provider’s checkout">
            <button type="button" aria-pressed="true" data-scene="handshake">Stripe</button>
            <button type="button" aria-pressed="false" data-scene="phone">PayPal</button>
            <button type="button" aria-pressed="false" data-scene="handoff">Square</button>
          </div>
          <div className="checkout-step">
            <img src="/mobile-home/chair.webp" alt="" />
            <div><strong>Hocalist listing</strong><span id="checkout-item">Lounge chair · $180</span></div>
            <span className="linked" aria-label="Payment link added">✓</span>
          </div>
          <span className="checkout-arrow" aria-hidden="true">↓</span>
          <div className="checkout-step checkout-target" role="status" aria-atomic="true">
            <span className="external" aria-hidden="true">↗</span>
            <div><strong>Opens Stripe checkout</strong><span>The buyer pays on Stripe’s site.</span></div>
          </div>
          <div className="payment-scene">
            <img data-scene="phone" src="/mobile-home/payment-phone.webp" alt="A buyer shows the seller her phone" hidden />
            <img data-scene="handshake" src="/mobile-home/payment-handshake.webp" alt="The buyer and seller shake hands" />
            <img data-scene="handoff" src="/mobile-home/payment-handoff.webp" alt="The seller hands the buyer her purchase" hidden />
          </div>
          <div className="payment-caption">Example with Stripe</div>
        </div>
      </section>
      <div className="story-track" id="seller-benefits" aria-label="Seller benefits">
        <div><article className="story-card lead-example">
          <h3>Complimentary leads every month.</h3>
          <div className="story-visual">
            <div className="price-pair">Free<b>3</b></div>
            <div className="price-pair">Pro<b>10</b></div>
            <div className="price-pair">Elite<b>20</b></div>
          </div>
          <p>For requests with a maximum budget of $100 or less.</p>
          <div className="cleaning-request"><span>House cleaning<b>$75 budget</b></span></div>
          <div className="lead-steps">
            <span>First reply</span>
            <span>$0 targeting fee</span>
          </div>
          <p>Your first reply or confirmation uses one available lead and waives the fee.</p>
        </article></div>
      </div>
    <section id="seller-faq" aria-labelledby="seller-faq-title">
      <h2 id="seller-faq-title" tabIndex={-1}>Frequently asked questions</h2>
      <div className="questions">
        <details>
          <summary>Am I the only seller targeting a customer?</summary>
          <p>Not necessarily. Other sellers can send offers for the same request. The buyer can chat with several sellers before choosing one. Share your price, availability and what’s included to help them compare offers.</p>
        </details>
        <details>
          <summary>Do I pay a fee if the customer never replies?</summary>
          <p>If the buyer never responds and you take no further action, you pay nothing. Sending an offer is free. If the buyer accepts your offer, Hocalist may temporarily reserve credits or a complimentary lead. Your first reply or confirmation can trigger a fee, depending on your plan and the buyer’s budget.</p>
        </details>
        <details>
          <summary>How do I know if a customer is serious about buying?</summary>
          <p>Look at what the buyer needs, their budget and when they need it. With Elite, you can also see how many past requests led to confirmed purchases, when they last bought something and the reviews they left. These details help you decide which requests to pursue.</p>
        </details>
        <details>
          <summary>What’s the difference between a starting bid and a winning bid?</summary>
          <p>The <strong>starting bid</strong> is the amount shown as “Initial fee” in the app. It can be $0 depending on your plan, the buyer’s budget and your available complimentary leads.</p>
          <p>The <strong>winning bid</strong> is the “Total fee if you win.” When you confirm the sale with the buyer’s PIN, you pay only the balance after any initial fee you’ve already paid.</p>
        </details>
      </div>
    </section>
    <div className="seller-footer">
      <a className="primary" href="/dashboard?role=seller">Get started as a seller →</a>
      <a className="download-link" href="/download/android" download>Download Hocalist for Android</a>
    </div>
  </dialog>
  <dialog id="seller-menu" aria-labelledby="seller-menu-title">
    <button className="close" aria-label="Close menu">×</button>
    <h2 id="seller-menu-title">Seller menu</h2>
    <nav aria-label="Seller sections">
      <button type="button" id="seller-home">← Back to home</button>
      <a href="/local-buyers">Find Local Buyers</a>
      <button type="button" data-section="seller-requests">Sample requests</button>
      <button type="button" data-section="seller-growth">Fees and benefits</button>
      <button type="button" data-section="store-demo">My store</button>
      <button type="button" data-section="payment-demo">Online payments</button>
      <button type="button" data-section="seller-benefits">Complimentary leads</button>
      <button type="button" data-section="seller-faq">Frequently asked questions</button>
    </nav>
  </dialog>
  <dialog id="store-preview" aria-labelledby="store-preview-title">
    <button className="close" aria-label="Close store preview">×</button>
    <h2 id="store-preview-title">Luis’s Home Decor</h2>
    <p>Orlando, FL · Buyer preview</p>
    <ul></ul>
    <a className="primary" href="/dashboard?role=seller">Open your own store →</a>
  </dialog>
  <dialog id="fee-guide" aria-labelledby="fee-title">
    <header>
      <h2 id="fee-title">Seller fees by plan</h2>
      <button type="button" className="close" aria-label="Close seller fees" autoFocus>×</button>
    </header>
    <div className="fee-content">
      <p><strong>Sending an offer is free.</strong> For budgets up to $100, your first reply or confirmation uses a complimentary lead when available.</p>
      <p>These starting totals apply to paid leads up to $100 with a $40+ wallet top-up.</p>
      <div className="questions">
        <details>
          <summary><span>Free seller</span><small>From $3.80</small></summary>
          <p><strong>$0/month · 3 complimentary leads.</strong> List one product or service in your store.</p>
          <p><strong>First contact from $1.14.</strong> At the lowest rate, you pay $1.14 when you first reply or confirm and $2.66 when you close the sale with the buyer’s PIN.</p>
          <p>For budgets over $100, you pay in the same two steps. The rate depends on the buyer’s budget.</p>
          <a className="primary" href="/dashboard?role=seller">Start free →</a>
        </details>
        <details>
          <summary><span>Pro seller</span><small>From $2.55</small></summary>
          <p><strong>$15/month · 10 complimentary leads.</strong> List up to 15 products or services, send invoices and save customers.</p>
          <p><strong>Up to $100.</strong> First contact costs $0. You pay the targeting fee only when you win and confirm the sale with the buyer’s PIN.</p>
          <p><strong>Above $100.</strong> The contact fee starts at about $1.43 when you first reply or confirm. You pay the balance when you confirm a winning sale by PIN.</p>
          <p>Pro includes 3 protected withdrawals per month.</p>
          <a className="primary" href="/billing?plan=pro#seller-plans">Start Pro · $15/month →</a>
          <a className="plan-signup" href="/dashboard?role=seller" target="_blank" rel="noopener" aria-label="Create a seller account in a new tab">Create a seller account first</a>
        </details>
        <details>
          <summary><span>Elite seller</span><small>From $1.60</small></summary>
          <p><strong>$30/month · 20 complimentary leads.</strong> Get Pro features, buyer insights and up to 50 store listings.</p>
          <p><strong>Up to $100.</strong> First contact costs $0. You pay the targeting fee only when you win and confirm the sale with the buyer’s PIN.</p>
          <p><strong>Above $100.</strong> The contact fee starts at about $1.25 and applies only after the buyer confirms a purchase with any seller. You pay the balance only when you win and confirm the sale by PIN.</p>
          <p>Elite includes 5 protected withdrawals per month.</p>
          <a className="primary" href="/billing?plan=elite#seller-plans">Start Elite · $30/month →</a>
          <a className="plan-signup" href="/dashboard?role=seller" target="_blank" rel="noopener" aria-label="Create a seller account in a new tab">Create a seller account first</a>
        </details>
      </div>
      <p className="fee-note">Your plan, the buyer’s maximum budget and your wallet credits determine your rate. See your exact fee in Plans &amp; credits. 1 HC = $2.</p>
    </div>
  </dialog>
    </>
  );
}
