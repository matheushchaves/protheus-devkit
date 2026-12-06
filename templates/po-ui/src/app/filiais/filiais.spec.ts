import { TestBed } from '@angular/core/testing';
import { ProBranchList, ProBranchService } from '@totvs/protheus-lib-core';
import { Observable, of, throwError } from 'rxjs';

import { Filiais } from './filiais';

function criar(resposta: Observable<ProBranchList>) {
  TestBed.configureTestingModule({
    imports: [Filiais],
    providers: [{ provide: ProBranchService, useValue: { getUserBranches: vi.fn(() => resposta) } }],
  });
  const fixture = TestBed.createComponent(Filiais);
  fixture.detectChanges();
  return fixture.componentInstance;
}

describe('Filiais', () => {
  it('carrega as filiais do usuário', () => {
    const filiais = criar(of({ items: [{ Code: '01', Description: 'Matriz' }], hasNext: false }));
    expect(filiais.itens()).toEqual([{ Code: '01', Description: 'Matriz' }]);
    expect(filiais.carregando()).toBe(false);
    expect(filiais.erro()).toBe('');
  });

  it('mostra o erro quando o REST falha', () => {
    const filiais = criar(throwError(() => new Error('401')));
    expect(filiais.itens()).toEqual([]);
    expect(filiais.carregando()).toBe(false);
    expect(filiais.erro()).toContain('Não foi possível carregar as filiais');
  });
});
