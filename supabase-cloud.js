(() => {
  const cfg = window.TAMROI_SUPABASE_CONFIG || {};
  const ready = !!(window.supabase?.createClient && cfg.url?.startsWith('https://') && cfg.publishableKey && !cfg.publishableKey.startsWith('ใส่_'));
  const BUCKET = 'tamroi-shop-photos';
  let client, channel, uid;
  const objectUrls = new Map();
  const inferCategory = name => /ก๋วยเตี๋ยว/.test(name||'')?'ก๋วยเตี๋ยว':/ข้าวแกง/.test(name||'')?'ข้าวแกง':/(หมูปิ้ง|ปิ้งย่าง)/.test(name||'')?'ปิ้งย่าง':'อื่นๆ';
  const fromRow = r => ({id:r.id,name:r.name,category:r.category&&r.category!=='อื่นๆ'?r.category:inferCategory(r.name),landmark:r.landmark,menu:r.menu,lat:Number(r.lat),lng:Number(r.lng),first:r.first,status:r.status,orders:r.orders,img:r.img,owner:r.owner,photos:Array.isArray(r.photos)?r.photos:[],photoUrls:[]});
  const toRow = s => ({id:s.id,name:s.name,category:s.category||'อื่นๆ',landmark:s.landmark,menu:s.menu,lat:s.lat,lng:s.lng,first:s.first,status:s.status,orders:s.orders,img:s.photos?.length?s.photos[0]:(s.img?.startsWith('data:')?null:s.img),photos:Array.isArray(s.photos)?s.photos:[],owner:uid});
  const fromOrder = r => ({id:r.id,shopId:r.shop_id,shop:r.shop,items:r.items,budget:Number(r.budget),destination:r.destination,lat:Number(r.lat),lng:Number(r.lng),shopLat:Number(r.shop_lat),shopLng:Number(r.shop_lng),carry:Number(r.carry),tip:Number(r.tip),status:r.status,buyer:r.buyer,runner:r.runner,created:new Date(r.created_at).getTime(),compensation:Number(r.compensation||0)});
  async function resolvePhotos(shop) {
    if (!client || !shop.photos?.length) return shop;
    const bucket=client.storage.from(BUCKET), urls=[];
    for (const path of shop.photos) {
      if (!objectUrls.has(path)) {
        const {data,error}=await bucket.download(path);
        if(error) throw error;
        objectUrls.set(path,URL.createObjectURL(data));
      }
      urls.push(objectUrls.get(path));
    }
    return {...shop,photoUrls:urls,img:urls[0]||shop.img};
  }
  window.TamRoiCloud = {
    enabled: ready, get uid(){return uid;},
    async init(onChange) {
      if (!ready) return {enabled:false};
      client = window.supabase.createClient(cfg.url,cfg.publishableKey);
      let {data:{session}} = await client.auth.getSession();
      if (!session) { const {data,error}=await client.auth.signInAnonymously(); if(error) throw error; session=data.session; }
      uid=session.user.id;
      const [shopResult,orderResult,walletResult]=await Promise.all([
        client.from('shops').select('*').order('created_at'),
        client.from('orders').select('*').order('created_at',{ascending:false}),
        client.from('wallet_accounts').select('balance').eq('user_id',uid).maybeSingle()
      ]);
      if(shopResult.error)throw shopResult.error;
      if(orderResult.error)throw orderResult.error;
      channel=client.channel('tamroi-marketplace-live')
        .on('postgres_changes',{event:'*',schema:'public',table:'shops'},async payload=>{
          if(payload.eventType==='DELETE')onChange({type:'DELETE',id:payload.old.id});
          else onChange({type:payload.eventType,row:await resolvePhotos(fromRow(payload.new))});
        })
        .on('postgres_changes',{event:'INSERT',schema:'public',table:'order_events'},async payload=>{
          const {data,error}=await client.from('orders').select('*').order('created_at',{ascending:false});
          if(!error)onChange({type:'ORDER_SNAPSHOT',orders:data.map(fromOrder)});
        })
        .on('postgres_changes',{event:'*',schema:'public',table:'wallet_accounts',filter:'user_id=eq.'+uid},payload=>{
          if(payload.new?.user_id===uid)onChange({type:'WALLET',balance:Number(payload.new.balance||0)});
        }).subscribe(status=>{
          if(status==='SUBSCRIBED')window.dispatchEvent(new CustomEvent('tamroi-cloud-status',{detail:'online'}));
          else if(status==='CHANNEL_ERROR'||status==='TIMED_OUT')window.dispatchEvent(new CustomEvent('tamroi-cloud-status',{detail:'error'}));
        });
      return {enabled:true,uid,shops:await Promise.all(shopResult.data.map(row=>resolvePhotos(fromRow(row)))),orders:orderResult.data.map(fromOrder),wallet:Number(walletResult.data?.balance||0)};
    },
    async listOrders(){const {data,error}=await client.from('orders').select('*').order('created_at',{ascending:false});if(error)throw error;return data.map(fromOrder);},
    async createOrder(order){const {data,error}=await client.rpc('create_market_order',{p_id:order.id,p_shop_id:order.shopId,p_items:order.items,p_budget:order.budget,p_destination:order.destination,p_lat:order.lat,p_lng:order.lng,p_carry:order.carry});if(error)throw error;return fromOrder(data);},
    async claimOrder(id){const {data,error}=await client.rpc('claim_market_order',{p_order_id:id});if(error)throw error;return fromOrder(data);},
    async advanceOrder(id){const {data,error}=await client.rpc('advance_market_order',{p_order_id:id});if(error)throw error;return fromOrder(data);},
    async closeOrder(id){const {data,error}=await client.rpc('close_market_order',{p_order_id:id});if(error)throw error;return fromOrder(data);},
    async getWallet(){const {data,error}=await client.from('wallet_accounts').select('balance').eq('user_id',uid).maybeSingle();if(error)throw error;return Number(data?.balance||0);},
    async uploadShopPhotos(shopId, photos){
      if(!client||!uid) throw new Error('ยังไม่ได้เชื่อมต่อบัญชี');
      const bucket=client.storage.from(BUCKET), paths=[], uploaded=[];
      try {
        for(const photo of photos){
          const blob=await (await fetch(photo)).blob();
          const path=uid+'/'+shopId+'/'+crypto.randomUUID()+'.jpg';
          const {error}=await bucket.upload(path,blob,{contentType:'image/jpeg',cacheControl:'31536000',upsert:false});
          if(error) throw error;
          uploaded.push(path); paths.push(path);
        }
        return paths;
      } catch(error) {
        if(uploaded.length) await bucket.remove(uploaded).catch(()=>{});
        throw error;
      }
    },
    async updateShop(shop, updated, photos){
      let paths=Array.isArray(shop.photos)?shop.photos:[], uploaded=[];
      if(photos?.length){uploaded=await this.uploadShopPhotos(shop.id,photos);paths=uploaded;}
      const patch={name:updated.name,category:updated.category||'อื่นๆ',landmark:updated.landmark,menu:updated.menu,lat:updated.lat,lng:updated.lng,status:updated.status,photos:paths,img:uploaded[0]||paths[0]||(updated.img?.startsWith('blob:')||updated.img?.startsWith('data:')?null:updated.img)};
      const {data,error}=await client.from('shops').update(patch).eq('id',shop.id).eq('owner',uid).select().single();
      if(error){if(uploaded.length)await client.storage.from(BUCKET).remove(uploaded).catch(()=>{});throw error;}
      if(uploaded.length&&shop.photos?.length)await client.storage.from(BUCKET).remove(shop.photos).catch(()=>{});
      return resolvePhotos(fromRow(data));
    },
    async updateShopPhotos(shop, photos){return this.updateShop(shop,{...shop},photos);},
    async insertShop(shop){const {data,error}=await client.from('shops').insert(toRow(shop)).select().single();if(error)throw error;return resolvePhotos(fromRow(data));}
  };
})();
