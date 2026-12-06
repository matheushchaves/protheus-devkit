import { TestBed } from '@angular/core/testing';
import { ProAppConfigService, ProSessionInfoService } from '@totvs/protheus-lib-core';

import { Inicio } from './inicio';

function renderizar(dentroDoProtheus: boolean, empresa?: object, filial?: object) {
  TestBed.configureTestingModule({
    imports: [Inicio],
    providers: [
      { provide: ProAppConfigService, useValue: { insideProtheus: () => dentroDoProtheus } },
      { provide: ProSessionInfoService, useValue: { getCompany: () => empresa, getBranch: () => filial } },
    ],
  });
  const fixture = TestBed.createComponent(Inicio);
  fixture.detectChanges();
  return (fixture.nativeElement as HTMLElement).textContent ?? '';
}

describe('Inicio', () => {
  it('dentro do Protheus mostra empresa e filial da sessão', () => {
    const texto = renderizar(true, { Code: '99', CorporateName: 'Empresa Teste' }, { Code: '01', Description: 'Matriz' });
    expect(texto).toContain('Dentro do Protheus');
    expect(texto).toContain('99 - Empresa Teste');
    expect(texto).toContain('01 - Matriz');
  });

  it('fora do Protheus avisa que não há sessão', () => {
    const texto = renderizar(false);
    expect(texto).toContain('Fora do Protheus');
    expect(texto).toContain('sem sessão do Protheus');
  });
});
