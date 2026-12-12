"use strict";
const words = {
  pt: ["Painel de publicação","Publicar arquivo","Jogo","Versão do jogo","Função","HS Alto","HS Pescoço + Antena","HS Peito","Bala mágica","Arquivo (até 64 MiB)","Chave de publicação","Catálogo publicado","Nenhum arquivo publicado.","Publicado com sucesso.","Enviando…","Chave de publicação inválida.","Confira a versão e o nome do arquivo.","Escolha um arquivo de 1 byte a 64 MiB.","Falha ao acessar o servidor.","A publicação falhou.","Substituir a publicação existente para esta função e versão?"],
  en: ["Publishing dashboard","Publish file","Game","Game version","Feature","HS High","HS Neck + Antenna","HS Chest","Magic bullet","File (up to 64 MiB)","Publishing key","Published catalog","No files published.","File published.","Uploading…","Invalid publishing key.","Check the version and filename.","Choose a file between 1 byte and 64 MiB.","Cannot reach the server.","Publication failed.","Replace the existing release for this feature and version?"],
  es: ["Panel de publicación","Publicar archivo","Juego","Versión del juego","Función","HS Alto","HS Cuello + Antena","HS Pecho","Bala mágica","Archivo (hasta 64 MiB)","Clave de publicación","Catálogo publicado","No hay archivos publicados.","Archivo publicado.","Enviando…","Clave de publicación incorrecta.","Revisa la versión y el nombre del archivo.","Elige un archivo de 1 byte a 64 MiB.","No se pudo acceder al servidor.","Falló la publicación.","¿Reemplazar la publicación existente para esta función y versión?"]
};
const keys = "title publish game version feature high neck chest magic file key catalog empty done busy auth fields size offline fail replace".split(" ");
const lang = document.querySelector("#language"), form = document.querySelector("form");
const statusBox = document.querySelector("#status");
lang.value = localStorage.getItem("lang") || (navigator.language.startsWith("es") ? "es" : navigator.language.startsWith("en") ? "en" : "pt");
if (!words[lang.value]) lang.value = "pt";
let releases = [], loaded = false;
const t = key => words[lang.value][keys.indexOf(key)];
function render() {
  document.documentElement.lang = lang.value === "pt" ? "pt-BR" : lang.value;
  document.querySelectorAll("[data-i]").forEach(el => el.textContent = t(el.dataset.i));
  const list = document.querySelector("#releases");
  list.replaceChildren();
  for (const item of releases) {
    const row = document.createElement("li"), name = document.createElement("strong");
    const game = document.createElement("small"), filename = document.createElement("code");
    name.textContent = t(item.feature);
    game.textContent = (item.game === "ff" ? "Free Fire" : "Free Fire MAX") + " · " + item.version + " · " + item.id;
    filename.textContent = item.filename;
    row.append(name, game, filename);
    list.append(row);
  }
  document.querySelector("#empty").textContent = loaded ? (releases.length ? "" : t("empty")) : t("offline");
}
async function refresh() {
  try {
    const response = await fetch("/api/catalog", {cache:"no-store"});
    if (!response.ok) throw Error();
    releases = (await response.json()).releases;
    loaded = true;
  } catch { loaded = false; }
  render();
}
lang.onchange = () => { localStorage.setItem("lang",lang.value); statusBox.textContent = ""; render(); };
form.onsubmit = async event => {
  event.preventDefault();
  const values = new FormData(form), file = values.get("file");
  if (!file.size || file.size > 64*1024*1024) { statusBox.textContent = t("size"); return; }
  const params = new URLSearchParams({filename:file.name});
  for (const key of ["game","version","feature"]) params.set(key,values.get(key));
  if (releases.some(r => ["version","feature","game"].every(k => r[k] === values.get(k))) && !confirm(t("replace"))) return;
  const button = form.querySelector("button");
  button.disabled = true;
  statusBox.textContent = t("busy");
  try {
    const res = await fetch("/api/publish?" + params,{method:"POST",headers:{Authorization:"Bearer " + values.get("token")},body:file});
    if (!res.ok) {
      const key = (await res.json()).error;
      statusBox.textContent = t(["auth","fields","size"].includes(key) ? key : "fail");
      return;
    }
    statusBox.textContent = t("done");
    await refresh();
  } catch { statusBox.textContent = t("offline"); }
  finally {button.disabled = false;}
};
refresh();
