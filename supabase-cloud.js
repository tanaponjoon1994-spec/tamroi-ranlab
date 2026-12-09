(() => {
  const cfg = window.TAMROI_SUPABASE_CONFIG || {};
  const ready = !!(window.supabase?.createClient && cfg.url?.startsWith('https://') && cfg.publishableKey && !cfg.publishableKey.startsWith('ใส่_'));
  let client, channel, uid;
  const fromRow = r => ({id:r.id,name:r.name,landmark:r.landmark,menu:r.menu,lat:Number(r.lat),lng:Number(r.lng),first:r.first,status:r.status,orders:r.orders,img:r.img,owner:r.owner});
  const toRow = s => ({id:s.id,name:s.name,landmark:s.landmark,menu:s.menu,lat:s.lat,lng:s.lng,first:s.first,status:s.status,orders:s.orders,img:s.img?.startsWith('data:')?null:s.img,owner:uid});
  window.TamRoiCloud = {
    enabled: ready, get uid(){return uid;},
    async init(onChange) {
      if (!ready) return {enabled:false};
      client = window.supabase.createClient(cfg.url,cfg.publishableKey);
      let {data:{session}} = await client.auth.getSession();
      if (!session) { const {data,error}=await client.auth.signInAnonymously(); if(error) throw error; session=data.session; }
      uid=session.user.id;
      const {data,error}=await client.from('shops').select('*').order('created_at');
      if(error) throw error;
      channel=client.channel('tamroi-shops-live').on('postgres_changes',{event:'*',schema:'public',table:'shops'},payload=>{
        if(payload.eventType==='DELETE') onChange({type:'DELETE',id:payload.old.id});
        else onChange({type:payload.eventType,row:fromRow(payload.new)});
      }).subscribe(status=>{if(status==='SUBSCRIBED'){window.dispatchEvent(new CustomEvent('tamroi-cloud-status',{detail:'online'}));client.from('shops').select('*').order('created_at').then(({data,error})=>{if(!error&&data)onChange({type:'SNAPSHOT',rows:data.map(fromRow)})})} else if(status==='CHANNEL_ERROR'||status==='TIMED_OUT')window.dispatchEvent(new CustomEvent('tamroi-cloud-status',{detail:'error'}));});
      return {enabled:true,uid,shops:data.map(fromRow)};
    },
    async insertShop(shop){const {data,error}=await client.from('shops').insert(toRow(shop)).select().single();if(error)throw error;return fromRow(data);}
  };
})();
