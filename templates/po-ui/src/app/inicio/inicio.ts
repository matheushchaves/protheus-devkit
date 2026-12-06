import { Component, inject } from '@angular/core';
import { PoInfoModule, PoPageModule, PoWidgetModule } from '@po-ui/ng-components';
import { ProAppConfigService, ProBranch, ProCompany, ProSessionInfoService } from '@totvs/protheus-lib-core';

const SEM_SESSAO = 'sem sessão do Protheus';

@Component({
  selector: 'app-inicio',
  imports: [PoPageModule, PoWidgetModule, PoInfoModule],
  templateUrl: './inicio.html',
})
export class Inicio {
  private readonly appConfig = inject(ProAppConfigService);
  private readonly sessao = inject(ProSessionInfoService);

  readonly dentroDoProtheus = this.appConfig.insideProtheus();
  readonly onde = this.dentroDoProtheus ? 'Dentro do Protheus (FWCallApp)' : 'Fora do Protheus (npm start)';
  readonly empresa = descrever(this.sessao.getCompany(), (e: ProCompany) => [e.Code, e.CorporateName]);
  readonly filial = descrever(this.sessao.getBranch(), (f: ProBranch) => [f.Code, f.Description]);
}

function descrever<T>(valor: T | undefined, partes: (valor: T) => Array<string | undefined>): string {
  if (!valor) {
    return SEM_SESSAO;
  }
  const texto = partes(valor)
    .filter((parte) => !!parte)
    .map((parte) => String(parte).trim())
    .join(' - ');
  return texto || SEM_SESSAO;
}
