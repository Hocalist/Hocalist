export function mountMobileHome(root) {
  const observers = [];
  function observe(callback, options) {
    const observer = new IntersectionObserver(callback, options);
    observers.push(observer);
    return observer;
  }

    const find = selector => root.querySelector(selector);
    const sellers = [...root.querySelectorAll('.seller')];
    const confirmButton = find('#confirm');
    const counter = find('.counter');
    const rewardAmount = find('#result');
    const rewardFill = find('.counter-fill');
    const downloadApp = find('#download-app');
    const reduced = matchMedia('(prefers-reduced-motion: reduce)');
    const offers = { Maya:'$180', Luis:'$295', Dan:'$350' };
    const next = find('#continue');
    const cashCoin = find('.cash-cue .coin');
    function playCashCue() {
      cashCoin.classList.remove('celebrate');
      void cashCoin.offsetWidth;
      cashCoin.classList.add('celebrate');
    }
    const budget = find('#budget');
    const matches = find('.matches');
    const rewards = find('#rewards');
    const cards = [...root.querySelectorAll('.offer')];
    const moveTo = section => section.scrollIntoView({behavior:reduced.matches?'instant':'smooth',block:'start'});
    const budgetCard = find('.budget-card');
    const limits = [...root.querySelectorAll('[data-limit]')];
    const label = find('.budget-row label');
    const times = [...root.querySelectorAll('.slot')];
    const propose = find('#propose');
    const digits = find('#digits');
    const purchase = find('#pin-stage');
    const pinEntry = find('#pin-entry');
    const confirmed = find('#confirmed');
    const result = find('#reward-result');
    let selected, pending = false, paid = false, meetingTime;
    const show = el => el.scrollIntoView({behavior:reduced.matches?'instant':'smooth',block:'nearest'});
    function resetPurchase() {
      purchase.hidden = true;
      pinEntry.hidden = false;
      confirmed.hidden = true;
      digits.classList.remove('revealed','verified');
      propose.classList.remove('confirmed');
      confirmButton.disabled = false;
      confirmButton.textContent = 'Let '+selected+' enter the PIN';
    }
    const local = find('#local');
    const storyEntrance = observe(entries => {
      for (const entry of entries) {
        const card = entry.target.querySelector('.story-card');
        if (entry.isIntersecting) card.classList.add('entering');
        else if (entry.boundingClientRect.top >= entry.rootBounds.bottom) card.classList.remove('entering');
      }
    },{rootMargin:'0px 0px -10% 0px'});
    root.querySelectorAll('#buyer-story .story-card').forEach(card=>storyEntrance.observe(card.parentElement));
    const listings = find('.listings');
    const bikes = [
      ['City bike',350],['Commuter bike',420],['Vintage bike',380],['City cruiser',360],
      ['Road bike',450],['Touring bike',490],['Fixed gear',325],['Hybrid bike',395]
    ];
    bikes.forEach(([name,price],index) => {
      const row = document.createElement('li');
      const photo = document.createElement('span');
      photo.className = 'listing-photo';
      photo.style.setProperty('--x',index%2 ? '100%' : '0%');
      photo.style.setProperty('--y',Math.floor(index/2)*100/3+'%');
      row.append(photo);
      row.insertAdjacentHTML('beforeend','<span>'+name+'<strong>$'+price+'</strong></span>');
      listings.append(row);
    });
    listings.onscroll = () => {
      const end = listings.scrollTop+listings.clientHeight >= listings.scrollHeight-2;
      find('.listing-window').classList.toggle('at-end',end);
      find('.scroll-cue').textContent = end ? 'Still over $300?' : 'Scroll for more listings ↓';
    };
    const search = find('#market-search');
    const request = find('#market-request');
    function switchMarket(showRequest) {
      const pills = find('.search-pills');
      const start = pills.getBoundingClientRect();
      search.hidden = showRequest;
      request.hidden = !showRequest;
      const target = showRequest ? request.querySelector('h2') : find('#bring-deals');
      target.focus({preventScroll:true});
      moveTo(find('#comparison'));
      if (showRequest && !reduced.matches) {
        const preview = request.querySelector('.receipt');
        const end = preview.getBoundingClientRect();
        preview.animate([
          {transform:'translateY('+(start.top-end.top)+'px) scaleY('+(start.height/end.height)+')',opacity:.5},
          {transform:'none',opacity:1}
        ],{duration:440,easing:'ease-out'});
      }
    }
    find('#bring-deals').onclick = () => switchMarket(true);
    find('#back-search').onclick = () => switchMarket(false);
    find('#compare-offers').onclick = () => {
      if (pending) return;
      budget.value = 300;
      budget.oninput();
      startRequest(true);
    };
    const roles = local.querySelectorAll('.roles button');
    const examples = local.querySelectorAll('.examples button');
    const motion = find('.deal-motion');
    const samples = [
      {prices:[180,295],budget:300,time:'Today'},
      {prices:[45,65],budget:80,time:'This week'},
      {prices:[40,55],budget:60,time:'Today'}
    ];
    let example = 0;
    function updateInvitation() {
      const role = find('.roles [aria-pressed=true]').dataset.role;
      const buyer = role === 'buyer';
      const sample = samples[example];
      find('#join-title').textContent = buyer ? 'Ready for your first deal?' : 'Ready to find your next buyer?';
      find('#join-copy').textContent = buyer
        ? 'Post what you need and set your budget. Let local sellers come to you.'
        : 'See what people nearby need and send an offer that fits their budget.';
      find('#join-account').href = '/dashboard?role='+role;
      Array.from(find('.deal-picture').children).forEach((image,index)=>image.hidden=index!==example);
      const bubbles = motion.querySelectorAll('.deal-bubble');
      bubbles.forEach((bubble,index)=>{
        bubble.querySelector('.portrait').hidden = !buyer;
        bubble.querySelector('span:nth-child(2)').textContent = buyer ? bubble.dataset.name : (index ? 'Needed' : 'Budget');
        bubble.querySelector('b').textContent = buyer ? '$'+sample.prices[index] : (index ? sample.time : '$'+sample.budget);
      });
      motion.classList.remove('active');
      void motion.offsetWidth;
      motion.classList.add('active');
    }
    for(const group of [roles,examples]){
      group.forEach((button,index)=>button.onclick=()=>{
        group.forEach(option=>option.setAttribute('aria-pressed',String(option===button)));
        if(group===examples) example=index;
        updateInvitation();
      });
    }
    const invitationObserver = observe(entries=>{
      if(entries[0].isIntersecting) motion.classList.add('active');
      else motion.classList.remove('active');
    },{threshold:.25});
    invitationObserver.observe(motion);
    const radius = find('#radius');
    const shopList = find('.shops');
    const shopView = find('#shop-view');
    const exploreLocal = find('#explore-local');
    const openShop = find('#open-shop');
    const nearby = [
      {name:'Maya',type:'Bike shop',miles:0.8,x:40,y:43,items:[['City bike + helmet',180],['Cruiser bike',220]]},
      {name:'Luis',type:'Bike repair',miles:2.1,x:65,y:53,items:[['Bike tune-up',45],['City bike + delivery',295]]},
      {name:'Dan',type:'Used bikes',individual:true,miles:4.6,x:70,y:32,items:[['Used commuter bike',125],['Mountain bike',210]]},
      {name:'Nina',type:'Bike gear',miles:6.2,x:23,y:66,face:0,items:[['Helmet',30],['Bike lock',18]]},
      {name:'Eli',type:'Bike rentals',miles:7.8,x:28,y:25,face:50,items:[['Day rental',25],['Weekend rental',45]]},
      {name:'Rose',type:'E-bikes',miles:9.4,x:80,y:78,face:100,items:[['Electric cruiser',850],['Folding e-bike',730]]}
    ];
    let activeShop;
    function selectShop(shop) {
      activeShop = shop;
      for (const item of nearby) {
        const selected = String(item === shop);
        item.pin.setAttribute('aria-pressed',selected);
        item.card.setAttribute('aria-pressed',selected);
      }
      openShop.textContent = 'See what '+shop.name+' offers →';
      shopList.scrollTo({left:shop.card.offsetLeft-shopList.offsetLeft,behavior:reduced.matches?'instant':'smooth'});
    }
    for (const shop of nearby) {
      const {name,type,miles,x,y,face} = shop;
      const photo = document.createElement('span');
      photo.className = 'art portrait';
      if (face !== undefined) {
        photo.classList.add('local-face');
        photo.style.setProperty('--face',face+'%');
      }
      const pin = document.createElement('button');
      pin.className = 'pin';
      pin.dataset.name = name;
      pin.setAttribute('aria-label',name+' · '+type+' · '+miles+' miles');
      Object.assign(pin.style,{left:x+'%',top:y+'%'});
      pin.append(photo);
      const card = document.createElement('button');
      card.className = 'shop';
      card.dataset.name = name;
      card.innerHTML = '<strong>'+name+'</strong><small>'+type+'</small><span>'+miles+' mi</span>';
      card.prepend(photo.cloneNode());
      pin.onclick = card.onclick = () => selectShop(shop);
      shop.pin = pin;
      shop.card = card;
      find('.streets').append(pin);
      shopList.append(card);
    }
    function updateRadius() {
      const miles = Number(radius.value);
      const distance = miles+(miles===1?' mile':' miles');
      find('#distance').textContent = distance;
      radius.setAttribute('aria-valuetext',distance);
      find('.range-ring').style.width = (24 + (miles-1)*7.2)+'%';
      let count = 0;
      for (const shop of nearby) {
        const visible = shop.miles <= miles;
        shop.pin.classList.toggle('enter',visible && shop.pin.hidden);
        shop.pin.hidden = shop.card.hidden = !visible;
        if (visible) count++;
      }
      find('#nearby-count').textContent = count+' nearby seller'+(count===1?'':'s');
      if (!activeShop || activeShop.card.hidden) selectShop(nearby[0]);
    }
    radius.oninput = updateRadius;
    exploreLocal.onclick = () => {
      find('#local-title').focus({preventScroll:true});
      moveTo(local);
    };
    find('.replay-map').onclick = () => moveTo(result);
    openShop.onclick = () => {
      const {name,type,miles,items,card} = activeShop;
      const photo = find('#shop-photo');
      photo.dataset.name = name;
      photo.replaceChildren(card.querySelector('.portrait').cloneNode());
      find('#shop-name').textContent = name+'’s listings';
      find('#shop-type').textContent = (activeShop.individual ? 'Individual seller' : type)+' · '+miles+' mi away';
      find('#shop-items').innerHTML = items.map(([item,price]) =>
        '<div class="shop-item"><span>'+item+'</span><strong>$'+price+'</strong></div>').join('');
      shopView.showModal();
    };
    shopView.querySelector('.close').onclick=()=>shopView.close();
    const showBudget = () => {
      if(pending) return;
      exploreLocal.hidden = true;
      find('.guide-actions').hidden=true;
      budgetCard.classList.remove('sent');
      label.textContent = 'Your bike budget';
      matches.hidden = true;
      rewards.hidden = true;
      moveTo(budgetCard);
      budget.focus({preventScroll:true});
    };
    find('#change').onclick = showBudget;
    limits.forEach(button => button.onclick = () => {
      budget.value = button.dataset.limit;
      budget.oninput();
    });
    budget.oninput = () => {
      const progress = 100*(Number(budget.value)-Number(budget.min))/(Number(budget.max)-Number(budget.min));
      budget.style.setProperty('--progress',progress+'%');
      limits.forEach(button=>button.setAttribute('aria-pressed',String(button.dataset.limit===budget.value)));
      find('#amount').textContent = '$150–$'+budget.value;
      find('.budget-label').textContent = 'Budget $150–$'+budget.value;
      budget.setAttribute('aria-valuetext', '$'+budget.value);
      matches.hidden = true;
      rewards.hidden = true;
      if(!reduced.matches) find('#amount').animate([{transform:'scale(1.07)'},{transform:'scale(1)'}],{duration:180});
    };
    find('#send').onclick = () => startRequest(false);
    function startRequest(fromComparison) {
      if(pending) return;
      exploreLocal.hidden = true;
      find('.guide-actions').hidden=true;
      search.hidden = false;
      request.hidden = true;
      listings.scrollTop = 0;
      find('#count').textContent = (fromComparison ? 2 : 3)+' offers received';
      find('.offer.dan').hidden = fromComparison;
      find('.seller[data-name=Dan]').hidden = fromComparison;
      find('.arrows span:last-child').hidden = fromComparison;
      find('.arrows span:nth-child(2)').firstChild.textContent = fromComparison ? '↙' : '↓';
      offers.Dan = '$'+budget.value;
      cards.forEach(card=>card.querySelector('b').textContent=offers[card.dataset.name]);
      sellers.forEach(card=>card.querySelector('small').textContent=offers[card.dataset.name]);
      budgetCard.classList.add('sent');
      label.textContent = 'City bike request';
      next.disabled = true;
      next.textContent = 'Choose an offer to continue';
      matches.hidden = false;
      rewards.hidden = true;
      selected = null;
      paid = false;
      if(!reduced.matches) {
        find('#count').animate([{opacity:0,transform:'translateY(14px)'},{opacity:1,transform:'none'}],{duration:440});
      }
      cards.forEach(card=>{
        card.setAttribute('aria-pressed','false');
        card.classList.remove('arriving');
        void card.offsetWidth;
        card.classList.add('arriving');
      });
      moveTo(fromComparison ? matches : budgetCard);
    }
    function choose(name) {
      if (pending) return;
      exploreLocal.hidden = true;
      find('.guide-actions').hidden=true;
      selected = name;
      meetingTime = null;
      times.forEach(button=>button.setAttribute('aria-pressed','false'));
      propose.textContent='Choose a time';
      propose.disabled=true;
      result.hidden = true;
      find('#change-seller').hidden = false;
      find('#meet-name').textContent = name+'.';
      root.querySelectorAll('.seller-name').forEach(el=>el.textContent=name);
      resetPurchase();
      times.forEach(button=>button.disabled=false);
      next.disabled = false;
      next.textContent = 'Continue with '+name+' ↓';
      paid = false;
      [...sellers,...cards].forEach(button => button.setAttribute('aria-pressed',String(button.dataset.name===name)));
      sellers.forEach(button=>{
        button.disabled = button.dataset.name !== name;
        button.setAttribute('aria-label',button.dataset.name+' '+offers[button.dataset.name]+(button.disabled?' · Locked for this purchase':' · Selected seller'));
      });
      find('.sellers').classList.remove('paid');
      find('#receipt').textContent = 'Buy from '+name;
      find('#price').textContent = offers[name]+' · City bike';
      if(!reduced.matches) find('.receipt-copy').animate([
        {opacity:.25,transform:'translateY(7px)'},{opacity:1,transform:'none'}
      ],{duration:290,easing:'ease-out'});
    }
    find('#change-seller').onclick = () => {
      if(pending) return;
      rewards.hidden=true;
      moveTo(matches);
    };
    cards.forEach(card => card.onclick = () => {
      if(pending) return;
      rewards.hidden = true;
      choose(card.dataset.name);
      playCashCue();
      if(!reduced.matches) next.animate([{transform:'scale(.98)'},{transform:'scale(1)'}],{duration:240});
    });
    next.onclick = () => {
      if(pending || !selected) return;
      rewards.hidden = false;
      moveTo(rewards);
    };
    times.forEach(button => button.onclick = () => {
      if(pending || paid) return;
      if(meetingTime !== button.dataset.time) resetPurchase();
      meetingTime = button.dataset.time;
      times.forEach(slot=>slot.setAttribute('aria-pressed',String(slot===button)));
      propose.textContent = purchase.hidden ? 'Propose meetup' : 'View purchase PIN ↓';
      propose.disabled = false;
    });
    propose.onclick = () => {
      if(pending || paid || !meetingTime || !selected) return;
      if(purchase.hidden) {
        find('#meet-time').textContent=meetingTime+' · Orlando Public Library';
        purchase.hidden=false;
        digits.classList.add('revealed');
        propose.textContent='View purchase PIN ↓';
        if(!reduced.matches) purchase.animate(
          [{opacity:0,transform:'translateY(20px)'},{opacity:1,transform:'none'}],
          {duration:420,easing:'ease-out'});
      }
      purchase.focus({preventScroll:true});
      moveTo(purchase);
    };
    async function moveCoin(source, index) {
      const box = source.getBoundingClientRect();
      const end = rewardAmount.getBoundingClientRect();
      const coin = source.cloneNode();
      coin.classList.add('flying');
      Object.assign(coin.style,{width:box.width+'px',left:box.x-root.getBoundingClientRect().x+'px',top:box.y-root.getBoundingClientRect().y+'px'});
      root.append(coin);
      const x = end.x + end.width*(.23+index*.27) - box.x - box.width/2;
      const y = end.y + end.height*.44 - box.y - box.height/2;
      const motion = coin.animate([
        {transform:'translate(0,0) scale(1)'},
        {transform:'translate(0,-12px) rotate(-12deg) scale(1.09)',offset:.16},
        {transform:'translate('+x*.33+'px,'+y*.46+'px) rotate(15deg) scale(1.06)',offset:.54},
        {transform:'translate('+x+'px,'+y+'px) rotate(-10deg) scale(.58)',opacity:0}
      ],{duration:900,delay:index*190,easing:'ease-in-out',fill:'both'});
      try { await motion.finished; } finally { coin.remove(); }
    }
    // The preview illustrates a sample amount, independent of the live payout rules.
    const sampleCents = 500;
    function displayReward(cents) {
      rewardAmount.textContent = '$'+(cents/100).toFixed(2);
      rewardFill.style.transform = 'scaleX('+(cents/sampleCents)+')';
    }
    function countReward(){
      return new Promise(resolve=>{
        let start;
        function frame(now) {
          start ??= now;
          const progress = Math.min(1,(now-start)/1750);
          const eased = 1-Math.pow(1-progress,1.7);
          displayReward(Math.floor(sampleCents*eased));
          if(progress<1 && !reduced.matches) requestAnimationFrame(frame);
          else resolve();
        }
        requestAnimationFrame(frame);
      });
    }
    async function playRewards() {
      counter.disabled = true;
      counter.classList.remove('filled');
      displayReward(0);
      find('#status').textContent = 'From every eligible offer';
      const launch = find('.arrows');
      launch.classList.remove('landed');
      launch.scrollIntoView({behavior:reduced.matches?'instant':'smooth',block:'center'});
      if(!reduced.matches) {
        await new Promise(resolve=>setTimeout(resolve,320));
        find('.sellers').classList.add('paid');
        const coins = Array.from(launch.querySelectorAll('span:not([hidden]) .coin'),moveCoin);
        launch.classList.add('landed');
        await new Promise(resolve=>setTimeout(resolve,520));
        await Promise.all([...coins,countReward()]);
        rewardAmount.animate([{transform:'scale(1)'},{transform:'scale(1.09)'},{transform:'scale(1)'}],{duration:380});
      }
      displayReward(sampleCents);
      launch.classList.add('landed');
      find('.sellers').classList.add('paid');
      counter.classList.add('filled');
      find('#status').textContent = 'On hold for 30 days';
      counter.setAttribute('aria-label','Sample reward of $5.00 on hold for 30 days. Replay animation.');
      counter.disabled = false;
    }
    counter.onclick = async () => {
      if(pending || !paid) return;
      pending = true;
      await playRewards();
      pending = false;
    };
    confirmButton.onclick = async () => {
      if(!selected || pending || paid || purchase.hidden || !meetingTime) return;
      pending = true;
      confirmButton.disabled = true;
      confirmButton.textContent = selected+' is entering the PIN…';
      if(!reduced.matches) {
        for(const cell of digits.children){
          cell.animate([{transform:'scale(1)'},{transform:'scale(1.12)',background:'#c9f1d6'},{transform:'scale(1)'}],{duration:190});
          await new Promise(resolve=>setTimeout(resolve,115));
        }
        digits.classList.add('verified');
        await new Promise(resolve=>setTimeout(resolve,270));
      }
      pinEntry.hidden=true;
      confirmed.hidden=false;
      propose.textContent='✓ Meetup confirmed';
      propose.classList.add('confirmed');
      propose.disabled=true;
      times.forEach(button=>button.disabled=true);
      find('#change-seller').hidden=true;
      result.hidden=false;
      find('#receipt').textContent = 'Bought from '+selected;
      find('#price').innerHTML = offers[selected]+' · PIN confirmed <span class="check">✓</span>';
      await playRewards();
      exploreLocal.hidden = false;
      radius.value = 5;
      activeShop = null;
      updateRadius();
      paid = true;
      pending = false;
      show(downloadApp);
      find('.guide-actions').hidden=false;
    };
    const tour = find('#seller-tour');
    const storePreview = find('#store-preview');
    const feature = find('.store-feature');
    const storeOptions = tour.querySelectorAll('.store-options button');
    const paymentButtons = tour.querySelectorAll('.providers button');
    const paymentScenes = tour.querySelectorAll('.payment-scene img');
    const paymentCard = find('.payment-card');
    paymentButtons.forEach(button => {
      button.onclick = () => {
        const provider = button.textContent;
        paymentButtons.forEach(item => item.setAttribute('aria-pressed',String(item === button)));
        paymentScenes.forEach(scene => scene.hidden = scene.dataset.scene !== button.dataset.scene);
        find('.checkout-target strong').textContent = 'Opens ' + provider + ' checkout';
        find('.checkout-target div span').textContent = 'The buyer pays on ' + provider + '’s site.';
        find('.payment-caption').textContent = 'Example with ' + provider;
        paymentCard.classList.remove('playing');
        void paymentCard.offsetWidth;
        paymentCard.classList.add('playing');
      };
    });
    storeOptions.forEach(option => {
      const {name,price} = option.dataset;
      const image = option.querySelector('img');
      const row = document.createElement('li');
      const amount = document.createElement('strong');
      amount.textContent = price;
      row.append(image.cloneNode(),name,amount);
      storePreview.querySelector('ul').append(row);
      option.onclick = () => {
        option.classList.remove('touched');
        void option.offsetWidth;
        option.classList.add('touched');
        if(option.getAttribute('aria-pressed') === 'true') return;
        storeOptions.forEach(item => item.setAttribute('aria-pressed',String(item === option)));
        feature.querySelector('img').src = image.src;
        feature.querySelector('.price').textContent = price;
        find('#store-name').textContent = name;
        find('.checkout-step img').src = image.src;
        find('#checkout-item').textContent = name + ' · ' + price;
        feature.classList.remove('switching');
        void feature.offsetWidth;
        feature.classList.add('switching');
      };
    });
    find('#preview-store').onclick = () => storePreview.showModal();
    storePreview.querySelector('.close').onclick = () => storePreview.close();
    const leads = [
      {name:'Maya', miles:0.8, when:'Today', title:'City bike', picture:'bike', min:150, max:350, price:280,
       request:'I need a bike for my commute. A helmet would be a bonus.',
       message:'I’ll include a free helmet.'},
      {name:'Luis', miles:1.4, when:'This week', title:'Headphones', picture:'headphones', min:40, max:80, price:65,
       request:'I’m looking for wireless headphones for work calls.',
       message:'I’ll include a carrying case.'},
      {name:'Dan', miles:2.2, when:'Today', title:'Lawn care', picture:'mower', min:40, max:60, price:55,
       request:'I need my front and back lawns mowed before the weekend.',
       message:'I’ll trim the edges too.'}
    ];
    const wheel = find('.buyer-wheel');
    const buyerCard = wheel.querySelector('.lead-card');
    const dots = find('.buyer-dots');
    const positions = leads.map(()=>{
      const dot=document.createElement('span');
      dots.append(dot);
      return dot;
    });
    let drag=null, turning=false, skipClick=false;
    function orbit(angle) {
      const radians=angle*Math.PI/180;
      const depth=1-Math.cos(radians);
      const offset=Math.sin(radians)*44;
      return {
        transform:'translate3d('+offset+'%,'+(-depth*16)+'px,'+(-depth*190)+'px) rotateY('+angle+'deg)',
        opacity:Math.max(0, Math.min(1,(90-Math.abs(angle))/32))
      };
    }
    function draw(angle) {
      if(!reduced.matches) Object.assign(buyerCard.style,orbit(angle));
    }
    function resetCard() {
      buyerCard.style.transform='';
      buyerCard.style.opacity='';
    }
    function spin(from,to,duration,easing) {
      const frames=Array.from({length:16},(_,i)=>orbit(from+(to-from)*i/15));
      return buyerCard.animate(frames,{duration,easing}).finished;
    }
    async function turn(direction,start=0) {
      if(turning) return;
      turning=true;
      const index=(leads.indexOf(lead)-direction+leads.length)%leads.length;
      const next=()=>chooseLead(index);
      if(!reduced.matches) {
        const end=direction*90;
        await spin(start,end,direction?170:230,'ease-out');
        draw(end);
      }
      if(direction) {
        next();
        if(!reduced.matches) {
          draw(-direction*90);
          await spin(-direction*90,0,340,'cubic-bezier(.2,.72,.22,1)');
        }
      }
      resetCard();
      turning=false;
    }
    function handleSwipe(surface,move,finish) {
      surface.onpointerdown=event=>{
        if(!event.isPrimary || event.button!==0) return;
        if(event.target===priceSlider){
          skipClick=false;
          return;
        }
        if(turning) {
          skipClick=true;
          return;
        }
        skipClick=false;
        drag={id:event.pointerId,x:event.clientX,y:event.clientY,angle:0,started:event.timeStamp,swiping:false};
      };
      surface.onpointermove=event=>{
        if(!drag || event.pointerId!==drag.id) return;
        const dx=event.clientX-drag.x;
        const dy=event.clientY-drag.y;
        if(!drag.swiping) {
          if(Math.abs(dy)>Math.abs(dx) && Math.abs(dy)>8){drag=null;return}
          if(Math.abs(dx)<8 || Math.abs(dx)<Math.abs(dy))return;
          drag.swiping=true;
          skipClick=true;
          surface.setPointerCapture(event.pointerId);
        }
        drag.angle=move(dx);
      };
      function finishSwipe(event) {
        if(!drag || event.pointerId!==drag.id) return;
        const current=drag;
        drag=null;
        if(!current.swiping) return;
        const distance=event.clientX-current.x;
        const quick=event.timeStamp-current.started<260 && Math.abs(distance)>28;
        const changed=event.type==='pointerup' && (Math.abs(distance)>surface.clientWidth*.17 || quick);
        finish(changed?Math.sign(distance):0,current.angle);
      }
      surface.onpointerup=finishSwipe;
      surface.onpointercancel=finishSwipe;
      surface.onlostpointercapture=event=>{
        if(event.target===surface) finishSwipe(event);
      };
      surface.addEventListener('click',event=>{
        if(event.detail && (skipClick || turning)) {
          event.preventDefault();
          event.stopPropagation();
          skipClick=false;
        }
      },true);
    }
    handleSwipe(wheel,dx=>{
      const angle=Math.max(-72,Math.min(72,dx/wheel.clientWidth*185));
      draw(angle);
      return angle;
    },turn);
    wheel.onkeydown=event=>{
      if(event.target===wheel && (event.key==='ArrowLeft'||event.key==='ArrowRight')) {
        event.preventDefault();
        turn(event.key==='ArrowLeft'?1:-1);
      }
    };
    const priceSlider = find('#offer-price');
    const priceOutput = find('#offer-amount');
    let lead = leads[0], amountOffered = lead.price;
    function updateOfferPrice() {
      amountOffered = Number(priceSlider.value);
      const progress = (amountOffered-lead.min)/(lead.max-lead.min)*100;
      priceSlider.style.setProperty('--progress',progress+'%');
      priceSlider.setAttribute('aria-valuetext','$'+amountOffered);
      priceOutput.textContent = '$'+amountOffered;
    }
    priceSlider.oninput=updateOfferPrice;
    const histories = [
      {purchases:8,closed:10,reviews:6,last:'2 weeks'},
      {purchases:4,closed:6,reviews:3,last:'1 month'},
      {purchases:5,closed:8,reviews:4,last:'3 weeks'}
    ];
    const historyCard = find('.seller-insights');
    const pitchObserver = observe(entries=>{
      for(const entry of entries){
        if(entry.isIntersecting && entry.intersectionRatio>=.5){
          entry.target.classList.add('play');
          pitchObserver.unobserve(entry.target);
        }
      }
    },{root:tour,threshold:.5});
    pitchObserver.observe(find('.withdrawal-pitch'));
    function showHistory(index) {
      historyCard.open=false;
      const history=histories[index];
      const available=history.closed>=5;
      find('.history-grid').hidden=find('.history-rows').hidden=!available;
      find('.limited-history').hidden=available;
      if(!available) return;
      const percent=Math.round(history.purchases/history.closed*100);
      const ring=find('.history-ring');
      ring.style.setProperty('--remaining',100-percent);
      ring.querySelector('b').textContent=percent+'%';
      find('.history-grid strong').textContent=history.purchases+' of '+history.closed;
      const rows=historyCard.querySelectorAll('.history-rows b');
      rows[0].textContent=history.reviews;
      rows[1].textContent=history.last;
    }
    function chooseLead(index) {
      lead = leads[index];
      positions.forEach((dot,i)=>dot.classList.toggle('current',i===index));
      buyerCard.setAttribute('aria-label',lead.name+', '+(index+1)+' of '+leads.length);
      const range = '$'+lead.min+'–$'+lead.max;
      tour.querySelectorAll('.lead-name').forEach(name=>name.textContent=lead.name);
      find('#seller-requests .lead-person').dataset.name=lead.name;
      showHistory(index);
      find('.lead-distance').textContent = lead.miles+' mi away';
      find('.lead-person .timing').textContent = lead.when;
      find('.lead-picture .deal-picture span').className = lead.picture;
      find('.lead-title h2').textContent = lead.title;
      find('.lead-title strong').textContent = range;
      find('.lead-request').textContent = lead.request;
      priceSlider.min=lead.min;
      priceSlider.max=lead.max;
      priceSlider.value=lead.price;
      find('.offer-message').textContent=lead.message;
      updateOfferPrice();
    }
    const feeGuide=find('#fee-guide');
    const feePlans=feeGuide.querySelectorAll('details');
    find('#compare-fees').onclick=()=>{
      feePlans.forEach(plan=>plan.open=false);
      feeGuide.showModal();
      feeGuide.scrollTop=0;
    };
    feeGuide.querySelector('.close').onclick=()=>feeGuide.close();
    feeGuide.onclick=event=>{
      if(event.target===feeGuide) feeGuide.close();
    };
    feePlans.forEach(plan=>{
      plan.ontoggle=()=>{
        if(!plan.open) return;
        feePlans.forEach(other=>{if(other!==plan) other.open=false;});
        const header=feeGuide.querySelector('header');
        const top=plan.getBoundingClientRect().top-header.getBoundingClientRect().bottom;
        if(top<0 || plan.getBoundingClientRect().bottom>feeGuide.getBoundingClientRect().bottom){
          feeGuide.scrollBy({top,behavior:reduced.matches?'instant':'smooth'});
        }
      };
    });
    const topicTabs=[...tour.querySelectorAll('.topic-tabs button')];
    function selectTopic(selected){
      topicTabs.forEach(tab=>{
        const active=tab===selected;
        tab.setAttribute('aria-selected',String(active));
        tab.tabIndex=active?0:-1;
        root.querySelector('#' + tab.getAttribute('aria-controls')).hidden=!active;
      });
    }
    topicTabs.forEach((tab,index)=>{
      tab.onclick=()=>selectTopic(tab);
      tab.onkeydown=event=>{
        const offsets={ArrowLeft:-1,ArrowRight:1,ArrowUp:-2,ArrowDown:2};
        let next=index+offsets[event.key];
        if(event.key==='Home') next=0;
        if(event.key==='End') next=topicTabs.length-1;
        if(!topicTabs[next]) return;
        event.preventDefault();
        selectTopic(topicTabs[next]);
        topicTabs[next].focus();
      };
    });
    const benefits = observe(entries => {
      for(const entry of entries){
        if(entry.isIntersecting) entry.target.classList.add('entering');
        else if(entry.boundingClientRect.top >= entry.rootBounds.bottom) entry.target.classList.remove('entering');
      }
    },{root:tour,rootMargin:'0px 0px -10% 0px'});
    benefits.observe(find('#seller-benefits .story-card'));
    chooseLead(0);
    function openSellerTour(){
      if(tour.open) return;
      tour.showModal();
      tour.scrollTop=0;
    };
    const sellerMenu = find('#seller-menu');
    tour.querySelector('.market-brand').onclick = event => {
      event.preventDefault();
      tour.close();
    };
    find('#buyer-home').onclick = () => tour.close();
    find('#seller-sections').onclick = () => sellerMenu.showModal();
    sellerMenu.querySelector('.close').onclick = () => sellerMenu.close();
    function showSellerSection(id) {
      const section = document.getElementById(id);
      const target = section.querySelector('.buyer-wheel,h2,h3');
      if(!target.hasAttribute('tabindex')) target.tabIndex = -1;
      target.focus({preventScroll:true});
      const offset = section.getBoundingClientRect().top - tour.querySelector('.market-header').getBoundingClientRect().bottom;
      tour.scrollBy({top:offset - 12, behavior:reduced.matches ? 'instant' : 'smooth'});
    }
    sellerMenu.querySelectorAll('[data-section]').forEach(button => {
      button.onclick = () => {
        sellerMenu.close();
        showSellerSection(button.dataset.section);
      };
    });
    find('.hero .sell').onclick = openSellerTour;
    root.querySelectorAll('.market-header nav a').forEach(link => {
      link.onclick = event => {
        if (link.hash === '#sellers') {
          event.preventDefault();
          if (tour.open) showSellerSection('seller-requests');
          else openSellerTour();
        } else if (link.hash === '#discover') {
          event.preventDefault();
          tour.close();
          moveTo(find('#buyer-story'));
        }
      };
    });
    const destinations = {'#discover':'#buyer-story','#how':'#comparison','#requests':'.budget-card','#safety':'#faq-title','#plans':'#join'};
    function navigate() {
      if (!matchMedia('(max-width:767px)').matches) return;
      if (location.hash === '#sellers') openSellerTour();
      else if (destinations[location.hash]) moveTo(find(destinations[location.hash]));
    }
    const mobile = matchMedia('(max-width:767px)');
    function closeOnDesktop(){
      if(!mobile.matches) root.querySelectorAll('dialog[open]').forEach(item=>item.close());
    }
    mobile.addEventListener('change',closeOnDesktop);
    window.addEventListener('hashchange',navigate);
    updateRadius();
    navigate();
    if(!reduced.matches) {
      const hero = find('.hero');
      const scene = find('.hero .scene');
      const picture = scene.querySelector('img');
      const layers = new Map(['headline','description','actions'].map(name=>[name,hero.querySelector('.'+name)]));
      for (const part of ['request','bike-layer']) {
        const layer = picture.cloneNode();
        layer.alt = '';
        layer.className = 'layer '+part;
        scene.append(layer);
        layers.set(part,layer);
      }
      const reveal = (...names) => names.forEach(name=>layers.get(name).classList.add('visible'));
      layers.get('bike-layer').onanimationend = () => {
        hero.classList.remove('animated');
        layers.forEach(layer=>layer.classList.remove('visible'));
      };
      const openingObserver = observe(entries=>{
        if (!entries[0].isIntersecting) return;
        openingObserver.disconnect();
        hero.classList.add('animated');
        setTimeout(()=>reveal('headline'),100);
        setTimeout(()=>reveal('description'),480);
        setTimeout(()=>reveal('actions'),620);
        setTimeout(()=>reveal('request'),720);
        setTimeout(()=>reveal('bike-layer'),980);
      },{threshold:.25});
      openingObserver.observe(hero);
      const cashObserver = observe(entries=>{
        if(entries.some(entry=>entry.isIntersecting)) playCashCue();
      },{threshold:.6});
      cashObserver.observe(cashCoin);
      const observer = observe(entries=>entries.forEach(entry=>{
        if(entry.isIntersecting){entry.target.classList.add('demo-reveal');observer.unobserve(entry.target)}
      }),{threshold:.12});
      root.querySelectorAll('.receipt,.sellers,.counter').forEach(el=>observer.observe(el));
    }
  return () => {
    observers.forEach(observer => observer.disconnect());
    window.removeEventListener('hashchange', navigate);
    mobile.removeEventListener('change',closeOnDesktop);
    root.querySelectorAll('.buyer-dots span,#store-preview li').forEach(item=>item.remove());
    root.querySelectorAll('.scene .layer').forEach(layer => layer.remove());
    root.querySelectorAll('.listings li,.streets .pin,.shops .shop').forEach(item => item.remove());
  };
}
