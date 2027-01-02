// Liest den Barcode aus einem Foto. index.html lädt diese Datei und zxing/ erst beim ersten Scannen.
// Alles geschieht hier im Browser, das Foto wird nirgends hingeschickt.
const startReader=()=>ZXingWASM.prepareZXingModule({overrides:{locateFile:file=>'zxing/'+file},fireImmediately:true}).catch(error=>{ZXingWASM.purgeZXingModule();throw error});

// Graustufen, zuerst quer und dann längs über 2r+1 Punkte gemittelt.
function smooth(a,w,h,r){
  const across=new Float32Array(w*h),out=new Float32Array(w*h),n=2*r+1,sum=new Float32Array(w),row=y=>Math.min(h-1,Math.max(0,y))*w;
  for(let y=0;y<h;y++){const i=y*w;let s=0;for(let x=-r;x<=r;x++)s+=a[i+Math.min(w-1,Math.max(0,x))];for(let x=0;x<w;x++){across[i+x]=s/n;s+=a[i+Math.min(w-1,x+r+1)]-a[i+Math.max(0,x-r)]}}
  for(let y=-r;y<=r;y++){const i=row(y);for(let x=0;x<w;x++)sum[x]+=across[i+x]}
  for(let y=0;y<h;y++){const i=y*w,next=row(y+r+1),last=row(y-r);for(let x=0;x<w;x++){out[i+x]=sum[x]/n;sum[x]+=across[next+x]-across[last+x]}}
  return out}
// Gegen Unschärfe: Was sich von der Umgebung abhebt, hebt sich danach stärker ab.
function sharpen(a,w,h,amount){const around=smooth(a,w,h,3),out=new Float32Array(a.length);for(let i=0;i<a.length;i++)out[i]=a[i]+amount*(a[i]-around[i]);return out}
// Gegen Dunkelheit und Schatten: überall gleich heller Mittelwert und gleich viel Kontrast.
function even(a,w,h){const mean=smooth(a,w,h,40),spread=new Float32Array(a.length);for(let i=0;i<a.length;i++)spread[i]=(a[i]-mean[i])**2;const wide=smooth(spread,w,h,40),out=new Float32Array(a.length);for(let i=0;i<a.length;i++)out[i]=128+55*(a[i]-mean[i])/Math.sqrt(wide[i]+20);return out}

// image ist ein ImageBitmap. Ergibt undefined, wenn nichts sicher zu erkennen ist.
async function readBarcode(image){
  const draw=(w,h,paint)=>{const canvas=document.createElement('canvas');canvas.width=w;canvas.height=h;const pen=canvas.getContext('2d',{willReadFrequently:true});pen.imageSmoothingQuality='high';paint(pen);return pen.getImageData(0,0,w,h)};
  const read=async picture=>{const {width:w,height:h}=picture,away=({topLeft:a,bottomRight:b})=>Math.hypot((a.x+b.x-w)/2,(a.y+b.y-h)/2);
    const found=(await ZXingWASM.readBarcodes(picture,{formats:['EAN13','EAN8','UPCA','UPCE'],tryHarder:true})).filter(f=>f.isValid).sort((a,b)=>away(a.position)-away(b.position));
    return found[0]?.text.replace(/^0(?=\d{12}$)/,'')}; // Sind mehrere zu sehen, gilt der in der Mitte. UPC-A hat 12 Ziffern, so merkt ihn sich auch die App.
  const shrink=Math.min(1,4000/Math.max(image.width,image.height)),w=Math.round(image.width*shrink)||1,h=Math.round(image.height*shrink)||1;
  // Das Foto, wie es ist, und für schräg gehaltene Packungen um 45 Grad gedreht. Um 90 Grad dreht der Leser selbst.
  for(const angle of [0,45]){const text=await read(draw(w,h,pen=>{pen.translate(w/2,h/2);pen.rotate(angle*Math.PI/180);pen.drawImage(image,-w/2,-h/2,w,h)}));if(text)return text}
  // Danach aufbereitet, die Mitte doppelt so groß. Dabei kann aus Rauschen ein Barcode mit gültiger Prüfziffer entstehen, deshalb müssen zwei Bilder dasselbe ergeben.
  const mw=Math.ceil(w*.55),mh=Math.ceil(h*.55),grey=({data})=>{const a=new Float32Array(data.length/4);for(let i=0;i<a.length;i++)a[i]=(data[4*i]+2*data[4*i+1]+data[4*i+2])/4;return a};
  const middle=()=>draw(2*mw,2*mh,pen=>pen.drawImage(image,(image.width-mw/shrink)/2,(image.height-mh/shrink)/2,mw/shrink,mh/shrink,0,0,2*mw,2*mh)),whole=()=>draw(w,h,pen=>pen.drawImage(image,0,0,w,h)),seen=new Set();
  for(const [picture,prepare] of [[middle,(a,...size)=>sharpen(a,...size,4)],[middle,even],[middle,(a,...size)=>even(smooth(a,...size,2),...size)],[whole,(a,...size)=>sharpen(a,...size,8)]]){
    const p=picture(),a=prepare(grey(p),p.width,p.height);for(let i=0;i<a.length;i++)p.data[4*i]=p.data[4*i+1]=p.data[4*i+2]=a[i];
    const text=await read(p);if(seen.has(text))return text;if(text)seen.add(text)}
}
