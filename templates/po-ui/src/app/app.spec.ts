import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { ProAppConfigService } from '@totvs/protheus-lib-core';

import { App, CONFIG_FORA_DO_PROTHEUS } from './app';

function criarApp(dentroDoProtheus: boolean) {
  const appConfig = {
    insideProtheus: vi.fn(() => dentroDoProtheus),
    loadAppConfig: vi.fn(() => Promise.resolve({})),
    callAppClose: vi.fn(),
  };
  TestBed.configureTestingModule({
    imports: [App],
    providers: [provideRouter([]), { provide: ProAppConfigService, useValue: appConfig }],
  });
  const fixture = TestBed.createComponent(App);
  fixture.detectChanges();
  return { fixture, app: fixture.componentInstance, appConfig };
}

describe('App', () => {
  beforeEach(() => sessionStorage.clear());

  it('tem o menu Início, Filiais e Sair', () => {
    const { app } = criarApp(false);
    expect(app.menus.map((item) => item.label)).toEqual(['Início', 'Filiais', 'Sair']);
  });

  it('fora do Protheus grava a configuração do app no sessionStorage', () => {
    const { appConfig } = criarApp(false);
    expect(JSON.parse(sessionStorage.getItem('ERPAPPCONFIG') ?? '{}')).toEqual(CONFIG_FORA_DO_PROTHEUS);
    expect(appConfig.loadAppConfig).not.toHaveBeenCalled();
  });

  it('dentro do Protheus carrega a configuração do FWCallApp', () => {
    const { appConfig } = criarApp(true);
    expect(appConfig.loadAppConfig).toHaveBeenCalled();
    expect(sessionStorage.getItem('ERPAPPCONFIG')).toBeNull();
  });

  it('Sair dentro do Protheus fecha o app', () => {
    const { app, appConfig } = criarApp(true);
    app.sair();
    expect(appConfig.callAppClose).toHaveBeenCalledWith(true);
  });
});
