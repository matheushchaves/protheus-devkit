# Frente 5A: Smart View no devkit — design

Data: 2026-12-06 · Tamanho: projeto · Status: implementado (ver "Ajustes na implementação")

## Intenção

A 12.1.2510 traz a integração nativa com o TOTVS Smart View (relatórios e BI; rotina `APCFG770` no Configurador). O objetivo é ter o Smart View no ambiente Docker, já ligado ao Protheus local, para desenvolver e testar relatórios. Também é a base do exemplo de provedor de dados em TLPP (frente 5D).

## Objetivos

1. `./start.sh --com-smartview` e `./start.ps1 -ComSmartView` sobem o Smart View junto com o ambiente.
2. A instalação do Smart View sobrevive a `stop`/`start` (volume próprio).
3. README e `AGENTS.md` explicam a configuração inicial e a ligação com o Protheus.
4. O Protheus fica configurado para abrir relatórios Smart View (Configurador, `APCFG770`).

## Não objetivos

- Relatórios ou provedores customizados (frente 5D).
- Smart View para produção ou imagem própria.

## Anti-objetivos

- Subir o Smart View por padrão: ele consome memória, então só sobe com a opção.
- Senha no `docker-compose.yml` ou em arquivo versionado.

## Restrições (fatos verificados)

- Não há imagem oficial. A única é da comunidade: `juliansantosinfo/totvs_smartview:3.9.0.4558336` (amd64, 248 MB, sem licença declarada).
- O container roda o **Smart View Agent** (`TReports.Agent`, porta 7019, assistente em `/setup`). O agente baixa o servidor ("Host") do feed oficial `https://smart-view.totvs.app/` e o Host atende na porta 7017. A primeira configuração precisa de internet.
- O agente aceita SQLite, PostgreSQL, SQL Server, Redis e Oracle como banco.
- No Mac (QEMU), o agente sobe em cerca de 9 s e usa cerca de 220 MB. O Host ainda não foi testado.
- Do lado do Protheus, o endpoint de descoberta `/rest/.well-known/treports/security` já responde 200. O REST está com `SECURITY=1`.
- A TOTVS recomenda pelo menos 4 GB de RAM e 2 vCPUs para o Smart View.

## Abordagens consideradas

| Caminho | A favor | Contra |
|---|---|---|
| **A1. Container da comunidade no compose, como perfil opcional** (minha escolha) | Roda em Docker nos três sistemas, junto do resto | Imagem não oficial; depende do feed da TOTVS na instalação |
| A2. Instalar o Smart View direto na máquina (instalador da TOTVS) | Oficial | Fora do Docker; passos diferentes por sistema; não é reproduzível |
| A3. Não incluir | Nada a manter | Não atende ao pedido |

## Decisões

- **Compose:** serviço `smartview` com `profiles: [smartview]`, `platform: linux/amd64`, portas 7017 e 7019, volume `smartview-data` em `/totvs/smartview`, `TZ`, `depends_on: appserver`. A versão fica em `SMARTVIEW_TAG`, com padrão no compose.
- **Scripts:** `start.sh --com-smartview` / `start.ps1 -ComSmartView` acrescentam `--profile smartview`. Sem a opção, nada muda.
- **Banco do Smart View:** SQLite, sem container extra (escolha minha para desenvolvimento). Alternativa documentada: o Postgres da stack, com banco `smartview`.
- **Ligação com o Protheus:** no assistente, URL de descoberta `http://appserver:8081/rest/.well-known/treports/security`, com o usuário e a senha do `.env.local`.
- **Protheus:** em SIGACFG, "Configuração Smart View" (`APCFG770`), apontar para o Host (http://localhost:7017).
- **Docs:** seção "Smart View" no README e linha no `AGENTS.md`.

## Verificação (aceite)

1. Sem a opção, `docker compose ps` não lista o `smartview`.
2. Com a opção, o agente responde em http://localhost:7019 e o healthcheck fica `healthy`.
3. O assistente instala o Host, e a interface abre em http://localhost:7017.
4. O login no Smart View com o usuário do Protheus funciona (descoberta pelo REST).
5. O Smart View lista os objetos de negócio do Protheus, e um relatório padrão abre.
6. Depois de `docker compose stop` e `start`, o Smart View volta configurado.

## O que fica para quem implementar

- Os passos exatos do assistente e se o Host exige licença.
- O desempenho do Host sob o QEMU no Mac.
- Qual relatório padrão usar no aceite.

## Ajustes na implementação (fatos verificados)

| Item | Design | Implementado | Motivo |
|---|---|---|---|
| Banco do Smart View | SQLite | Postgres da stack, banco `smartview` (serviço `smartview-db` cria) | `libe_sqlite3.so` exige `GLIBC_2.33`; a imagem tem glibc mais antiga |
| Servidor sob QEMU | não testado | `DOTNET_EnableWriteXorExecute=0` | Sem isso, o servidor .NET dá segmentation fault |
| URL pública | http://localhost:7017 | http://smartview.localhost:7017 | O Protheus testa a URL de dentro do appserver; `localhost` lá é o próprio container. `extra_hosts` (`host-gateway`) no appserver e `hostname` no Smart View |
| Ligação com o Protheus | `APCFG770` | `ferramentas/liga-smartview` (mesmo endpoint `/.well-known/integrations/smartview`) | O assistente desiste depois de ~14 s; emulado, o servidor leva ~70 s |
| Conector | pelo assistente | `liga-smartview` (`POST /api/connectors/resources`, tipo `Native`) | Mesmo motivo; idempotente pelo nome |
| Licença | não definido | `license:5555` no assistente | O agente aceita o License Server de desenvolvimento |

Aceite: 1 a 6 conferidos no Mac (QEMU). O banco de demonstração quase não tem dados, então as visões voltam vazias.
