/* Banco de imagens: janela "Trocar imagem" (Criar anúncio e Aprovações) e envio de fotos do aparelho. */
(function(){
  const css=`.bi-fundo{position:fixed;inset:0;background:rgba(0,0,0,.7);z-index:9999;display:flex;align-items:center;justify-content:center;padding:12px}
.bi-caixa{background:#161616;border:1px solid #333;border-radius:14px;max-width:760px;width:100%;max-height:92vh;overflow:auto;padding:16px;color:#f5f5f5}
.bi-topo{display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:8px}.bi-topo h2{margin:0;font-size:1.1rem}
.bi-grade{display:grid;grid-template-columns:repeat(auto-fill,minmax(120px,1fr));gap:10px;margin:8px 0 14px}
.bi-foto{border:2px solid transparent;border-radius:10px;overflow:hidden;cursor:pointer;background:#fff;padding:0;text-align:left}
.bi-foto:hover,.bi-foto:focus{border-color:#D4AF37}.bi-foto img{width:100%;aspect-ratio:1;object-fit:contain;display:block;background:#fff}
.bi-foto span{display:block;font-size:.72rem;color:#222;padding:4px 6px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;background:#eee}
.bi-sec{font-size:.75rem;letter-spacing:.08em;color:#D4AF37;margin:10px 0 0;text-transform:uppercase}
.bi-envio{display:grid;gap:8px;border-top:1px solid #333;padding-top:12px;margin-top:6px}.bi-envio input[type=text]{width:100%}
.bi-msg{font-size:.85rem;color:#ccc;min-height:1em}`;
  const st=document.createElement('style');st.textContent=css;document.head.appendChild(st);

  // Reduz no próprio aparelho (máx. 1280 px, JPEG) e remove dados ocultos da foto (GPS etc.).
  async function reduzir(file){
    if(!file||!/^image\//.test(file.type))throw new Error('Escolha um arquivo de imagem.');
    const url=URL.createObjectURL(file);
    try{
      const img=new Image();await new Promise((ok,erro)=>{img.onload=ok;img.onerror=()=>erro(new Error('Não consegui abrir esta foto (se for HEIC do iPhone, envie como JPG).'));img.src=url});
      const k=Math.min(1,1280/Math.max(img.naturalWidth,img.naturalHeight)),c=document.createElement('canvas');
      c.width=Math.round(img.naturalWidth*k);c.height=Math.round(img.naturalHeight*k);
      const g=c.getContext('2d');g.fillStyle='#fff';g.fillRect(0,0,c.width,c.height);g.drawImage(img,0,0,c.width,c.height);
      return await new Promise((ok,erro)=>c.toBlob(b=>b?ok(b):erro(new Error('Falha ao converter a foto')),'image/jpeg',0.88));
    }finally{URL.revokeObjectURL(url)}
  }
  async function enviar(file,tags,miniId){
    const fd=new FormData();fd.append('foto',await reduzir(file),'foto.jpg');fd.append('tags',tags||'');if(miniId)fd.append('mini_id',miniId);
    const r=await fetch('/api/imagens',{method:'POST',body:fd}),j=await r.json();if(!r.ok)throw new Error(j.error||'Falha ao enviar');return j;
  }
  function etiquetaSugerida(titulo){
    return String(titulo||'').replace(/\b(miniatura|carrinho|carro|colecion[aá]vel|escala|1[:/]64|mattel|original)\b/gi,'').replace(/[.,;|()]/g,' ').replace(/\s+/g,' ').trim().split(' ').slice(0,8).join(' ').toLowerCase();
  }
  function cartao(f,escolher){
    const b=document.createElement('button');b.type='button';b.className='bi-foto';b.title=f.tags||'';
    const i=document.createElement('img');i.src=f.url;i.alt=f.tags||'foto';i.loading='lazy';
    const s=document.createElement('span');s.textContent=f.tags||'(sem etiquetas)';
    b.append(i,s);b.onclick=()=>escolher(f.url);return b;
  }
  function escolher(opts){
    opts=opts||{};
    return new Promise(resolve=>{
      const fundo=document.createElement('div');fundo.className='bi-fundo';
      fundo.innerHTML=`<div class="bi-caixa" role="dialog" aria-modal="true" aria-label="Trocar imagem">
<div class="bi-topo"><h2>Trocar imagem</h2><button type="button" class="button bi-fechar">Fechar</button></div>
<input type="text" class="bi-busca" placeholder="Buscar no banco (ex.: skyline r34 mini gt)">
<p class="bi-sec bi-t1">Sugestões para este anúncio</p><div class="bi-grade bi-sug"></div>
<p class="bi-sec">Outras fotos do banco</p><div class="bi-grade bi-rec"></div>
<div class="bi-envio"><p class="bi-sec" style="margin:0">Enviar do aparelho</p>
<input type="file" accept="image/*" class="bi-arquivo">
<label>Etiquetas (marca, modelo, número, cor)<input type="text" class="bi-tags"></label>
<button type="button" class="primary bi-enviar">Enviar e usar esta foto</button><p class="bi-msg" role="status"></p></div></div>`;
      const $=s=>fundo.querySelector(s),fim=v=>{document.removeEventListener('keydown',esc);fundo.remove();resolve(v)};
      const esc=e=>{if(e.key==='Escape')fim(null)};document.addEventListener('keydown',esc);
      fundo.addEventListener('click',e=>{if(e.target===fundo)fim(null)});$('.bi-fechar').onclick=()=>fim(null);
      $('.bi-tags').value=etiquetaSugerida(opts.titulo);
      async function carregar(texto){
        const p=new URLSearchParams({titulo:texto||''});if(opts.miniId)p.set('mini_id',opts.miniId);
        $('.bi-sug').textContent='Carregando…';$('.bi-rec').textContent='';
        try{const r=await fetch('/api/imagens/sugestoes?'+p),j=await r.json();
          $('.bi-sug').textContent='';$('.bi-rec').textContent='';
          j.sugestoes.forEach(f=>$('.bi-sug').append(cartao(f,fim)));j.recentes.forEach(f=>$('.bi-rec').append(cartao(f,fim)));
          if(!j.sugestoes.length)$('.bi-sug').textContent='Nenhuma foto do banco combina com este título. Busque acima ou envie uma do aparelho.';
          if(!j.recentes.length&&!j.sugestoes.length)$('.bi-rec').textContent='O banco ainda está vazio.';
        }catch(e){$('.bi-sug').textContent='Não consegui carregar o banco de imagens.'}
      }
      let t;$('.bi-busca').addEventListener('input',e=>{clearTimeout(t);t=setTimeout(()=>carregar(e.target.value||opts.titulo),300)});
      $('.bi-enviar').onclick=async()=>{const f=$('.bi-arquivo').files[0];if(!f)return $('.bi-msg').textContent='Escolha uma foto primeiro.';
        $('.bi-enviar').disabled=true;$('.bi-msg').textContent='Enviando…';
        try{const j=await enviar(f,$('.bi-tags').value,opts.miniId);fim(j.url)}catch(e){$('.bi-msg').textContent=e.message;$('.bi-enviar').disabled=false}};
      document.body.appendChild(fundo);carregar(opts.titulo);$('.bi-busca').focus();
    });
  }
  window.bancoImagens={escolher,enviar,reduzir,etiquetaSugerida};
})();
