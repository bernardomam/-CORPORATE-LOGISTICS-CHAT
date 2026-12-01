import test from 'node:test';
import assert from 'node:assert/strict';

import {
    sessaoDentroDoHorario
} from '../src/utils/horarioFuncionamento.js';

const data = (hora) => new Date('2026-11-24T' + hora + '-03:00');

test('Sessão não autoriza requisição às 07:59:59', () => {
    assert.equal(
        sessaoDentroDoHorario(
            data('07:00:00'),
            data('07:59:59')
        ),
        false
    );
});

test('Sessão pode autorizar requisição às 08:00:00', () => {
    assert.equal(
        sessaoDentroDoHorario(
            data('08:00:00'),
            data('08:00:00')
        ),
        true
    );
});

test('Sessão continua válida às 17:59:59 quando emitida às 17h', () => {
    assert.equal(
        sessaoDentroDoHorario(
            data('17:00:00'),
            data('17:59:59')
        ),
        true
    );
});

test('Sessão é encerrada às 18:00:00 mesmo que o JWT ainda não tenha expirado', () => {
    assert.equal(
        sessaoDentroDoHorario(
            data('17:00:00'),
            data('18:00:00')
        ),
        false
    );
});

test('Sessão expirada pelo limite de oito horas não autoriza novas requisições', () => {
    assert.equal(
        sessaoDentroDoHorario(
            data('08:00:00'),
            data('16:00:00')
        ),
        false
    );
});

test('Datas inválidas não autorizam a sessão', () => {
    assert.equal(
        sessaoDentroDoHorario(new Date(Number.NaN), data('10:00:00')),
        false
    );
});
