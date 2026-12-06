import { Component, OnInit, inject } from '@angular/core';
import { Router, RouterOutlet } from '@angular/router';
import { PoMenuItem, PoMenuModule, PoToolbarModule } from '@po-ui/ng-components';
import { ProAppConfig, ProAppConfigService } from '@totvs/protheus-lib-core';

/** Configuração usada com `npm start` (fora do Protheus). O proxy leva /api para o REST do Docker. */
export const CONFIG_FORA_DO_PROTHEUS: ProAppConfig = {
  name: 'devkit-po-ui',
  version: '1.0.0',
  productLine: 'poui',
  api_baseUrl: '',
};

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, PoMenuModule, PoToolbarModule],
  templateUrl: './app.html',
  styleUrl: './app.css',
})
export class App implements OnInit {
  private readonly router = inject(Router);
  private readonly appConfig = inject(ProAppConfigService);

  readonly menus: PoMenuItem[] = [
    { label: 'Início', link: '/' },
    { label: 'Filiais', link: '/filiais' },
    { label: 'Sair', action: () => this.sair() },
  ];

  ngOnInit(): void {
    if (this.appConfig.insideProtheus()) {
      this.appConfig.loadAppConfig();
    } else {
      sessionStorage.setItem('ERPAPPCONFIG', JSON.stringify(CONFIG_FORA_DO_PROTHEUS));
    }
  }

  sair(): void {
    if (this.appConfig.insideProtheus()) {
      this.appConfig.callAppClose(true);
    } else {
      this.router.navigate(['/']);
    }
  }
}
