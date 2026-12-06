// O Node 25+ expõe localStorage/sessionStorage globais que, sem --localstorage-file,
// não têm getItem/setItem e escondem os do jsdom. Aqui eles viram um armazenamento em memória.
function criarArmazenamento(): Storage {
  const dados = new Map<string, string>();
  return {
    get length() {
      return dados.size;
    },
    clear: () => dados.clear(),
    getItem: (chave: string) => dados.get(chave) ?? null,
    key: (indice: number) => Array.from(dados.keys())[indice] ?? null,
    removeItem: (chave: string) => {
      dados.delete(chave);
    },
    setItem: (chave: string, valor: string) => {
      dados.set(chave, String(valor));
    },
  };
}

for (const nome of ['localStorage', 'sessionStorage'] as const) {
  const atual = (globalThis as unknown as Record<string, Partial<Storage> | undefined>)[nome];
  if (typeof atual?.getItem !== 'function') {
    Object.defineProperty(globalThis, nome, { value: criarArmazenamento(), configurable: true, writable: true });
  }
}
