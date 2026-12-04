use std::{fs::File, io::{BufReader, BufWriter}};
fn main(){
  let a: Vec<String> = std::env::args().collect();
  let (inp,out)=(&a[1],&a[2]);
  let r = BufReader::new(File::open(inp).unwrap());
  let dom = if inp.ends_with(".rbxlx") { rbx_xml::from_reader_default(r).unwrap() } else { rbx_binary::from_reader(r).unwrap() };
  let root = dom.root();
  let refs: Vec<_> = root.children().to_vec();
  let w = BufWriter::new(File::create(out).unwrap());
  if out.ends_with(".rbxlx") { rbx_xml::to_writer_default(w,&dom,&refs).unwrap(); } else { rbx_binary::to_writer(w,&dom,&refs).unwrap(); }
  eprintln!("ok {} -> {}", inp, out);
}
