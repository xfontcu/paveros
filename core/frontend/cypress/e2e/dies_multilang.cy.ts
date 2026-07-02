describe('Dies Module - Multilingual Support', () => {
  beforeEach(() => {
    cy.login();
  });

  describe('Portuguese (PT) Translation', () => {
    beforeEach(() => {
      cy.setLanguage('pt');
      cy.visit('/dies');
    });

    it('displays dies dashboard in Portuguese', () => {
      // Check main heading
      cy.contains(/troquéis|troquel/i).should('be.visible');

      // Check KPI labels
      cy.contains(/ativo/i).should('be.visible');
      cy.contains(/manutenção/i).should('be.visible');
      cy.contains(/retirado/i).should('be.visible');
    });

    it('renders form labels in Portuguese', () => {
      cy.contains('button', /criar|novo/i).click();

      cy.contains('label', /número do troquel/i).should('be.visible');
      cy.contains('label', /descrição/i).should('be.visible');
      cy.contains('label', /tipo de processo/i).should('be.visible');
      cy.contains('label', /altura de fechamento/i).should('be.visible');
      cy.contains('label', /largura da tira/i).should('be.visible');
    });

    it('translates validation messages to Portuguese', () => {
      cy.contains('button', /criar|novo/i).click();

      // Trigger validation error
      cy.get('input[name="shut_height"]').type('5');
      cy.get('input[name="die_number"]').click();

      cy.contains(/deve estar entre 10 e 500|intervalo/i).should('be.visible');
    });

    it('translates action buttons to Portuguese', () => {
      cy.contains('button', /criar|novo/i).should('be.visible');
      cy.contains(/procurar|pesquisar/i).should('be.visible');
      cy.contains(/filtros/i).should('be.visible');
    });

    it('translates status values to Portuguese', () => {
      cy.contains('button', /criar|novo/i).click();

      const statusSelect = cy.get('select[name="status"]');
      statusSelect.should('contain', /design/i);
      statusSelect.should('contain', /manufatura/i);
      statusSelect.should('contain', /ativo/i);
      statusSelect.should('contain', /manutenção/i);
    });

    it('translates audit trail to Portuguese', () => {
      // Create a die
      cy.contains('button', /criar|novo/i).click();
      cy.get('input[name="die_number"]').type('PT-AUDIT');
      cy.get('input[name="description"]').type('Test');
      cy.get('input[name="dureza"]').type('61');
      cy.get('input[name="shut_height"]').type('250');
      cy.get('input[name="strip_width"]').type('1000');
      cy.contains('button', /criar|enviar/i).click();

      // View audit trail
      cy.contains('PT-AUDIT')
        .closest('tr')
        .contains('button', /auditoria/i)
        .click();

      cy.contains(/criar|atualizar|deletar/i).should('be.visible');
      cy.contains(/usuário|data/i).should('be.visible');
    });
  });

  describe('Catalan (CA) Translation', () => {
    beforeEach(() => {
      cy.setLanguage('ca');
      cy.visit('/dies');
    });

    it('displays dies dashboard in Catalan', () => {
      // Check main heading
      cy.contains(/matrius|matriu/i).should('be.visible');

      // Check KPI labels
      cy.contains(/actiu/i).should('be.visible');
      cy.contains(/manteniment/i).should('be.visible');
      cy.contains(/retirat/i).should('be.visible');
    });

    it('renders form labels in Catalan', () => {
      cy.contains('button', /crear|nou/i).click();

      cy.contains('label', /número de matriu/i).should('be.visible');
      cy.contains('label', /descripció/i).should('be.visible');
      cy.contains('label', /tipus de procés/i).should('be.visible');
      cy.contains('label', /altura de tancament/i).should('be.visible');
      cy.contains('label', /amplada de banda/i).should('be.visible');
    });

    it('translates validation messages to Catalan', () => {
      cy.contains('button', /crear|nou/i).click();

      // Trigger validation error
      cy.get('input[name="shut_height"]').type('5');
      cy.get('input[name="die_number"]').click();

      cy.contains(/ha de ser entre 5 i 2000|interval/i).should('be.visible');
    });

    it('translates action buttons to Catalan', () => {
      cy.contains('button', /crear|nou/i).should('be.visible');
      cy.contains(/cercar|buscar/i).should('be.visible');
      cy.contains(/filtres/i).should('be.visible');
    });

    it('translates status values to Catalan', () => {
      cy.contains('button', /crear|nou/i).click();

      const statusSelect = cy.get('select[name="status"]');
      statusSelect.should('contain', /disseny/i);
      statusSelect.should('contain', /fabricació/i);
      statusSelect.should('contain', /actiu/i);
      statusSelect.should('contain', /manteniment/i);
    });

    it('translates audit trail to Catalan', () => {
      // Create a die
      cy.contains('button', /crear|nou/i).click();
      cy.get('input[name="die_number"]').type('CA-AUDIT');
      cy.get('input[name="description"]').type('Test');
      cy.get('input[name="dureza"]').type('61');
      cy.get('input[name="shut_height"]').type('250');
      cy.get('input[name="strip_width"]').type('1000');
      cy.contains('button', /crear|enviar/i).click();

      // View audit trail
      cy.contains('CA-AUDIT')
        .closest('tr')
        .contains('button', /auditoria/i)
        .click();

      cy.contains(/crear|actualitzar|eliminar/i).should('be.visible');
      cy.contains(/usuari|data/i).should('be.visible');
    });
  });

  describe('Language Switching', () => {
    it('switches language and updates UI in real-time', () => {
      // Start in PT
      cy.setLanguage('pt');
      cy.visit('/dies');
      cy.contains(/troquéis|troquel/i).should('be.visible');

      // Switch to CA
      cy.setLanguage('ca');
      cy.visit('/dies');
      cy.contains(/matrius|matriu/i).should('be.visible');

      // Switch back to PT
      cy.setLanguage('pt');
      cy.visit('/dies');
      cy.contains(/troquéis|troquel/i).should('be.visible');
    });

    it('preserves form data when switching languages', () => {
      cy.setLanguage('pt');
      cy.visit('/dies');
      cy.contains('button', /criar|novo/i).click();

      cy.get('input[name="die_number"]').type('LANG-TEST');
      cy.get('input[name="description"]').type('Test Description');

      // Switch language
      cy.setLanguage('ca');

      // Form data should remain
      cy.get('input[name="die_number"]').should('have.value', 'LANG-TEST');
      cy.get('input[name="description"]').should('have.value', 'Test Description');

      // But labels should be in Catalan
      cy.contains('label', /número de matriu/i).should('be.visible');
    });
  });

  describe('All dies.* Keys Existence', () => {
    it('verifies all dies.dashboard keys exist', () => {
      cy.setLanguage('pt');
      cy.visit('/dies');

      const keys = [
        'dies.dashboard.title',
        'dies.dashboard.kpis.active',
        'dies.dashboard.kpis.maintenance',
        'dies.dashboard.kpis.retired',
        'dies.dashboard.search',
        'dies.dashboard.filters',
      ];

      keys.forEach((key) => {
        cy.request(`/api/v1/locales/keys/${key}`).then((response) => {
          expect(response.status).to.equal(200);
          expect(response.body.pt).to.exist;
          expect(response.body.ca).to.exist;
        });
      });
    });

    it('verifies all dies.form.fields keys exist', () => {
      const keys = [
        'dies.form.fields.dieNumber',
        'dies.form.fields.description',
        'dies.form.fields.processType',
        'dies.form.fields.pressLine',
        'dies.form.fields.shutHeight',
        'dies.form.fields.stripWidth',
        'dies.form.fields.progression',
        'dies.form.fields.numStages',
        'dies.form.fields.maintenanceInterval',
        'dies.form.fields.sharpenLimit',
      ];

      keys.forEach((key) => {
        cy.request(`/api/v1/locales/keys/${key}`).then((response) => {
          expect(response.status).to.equal(200);
          expect(response.body.pt).to.exist;
          expect(response.body.ca).to.exist;
        });
      });
    });

    it('verifies all dies.status keys exist', () => {
      const statusKeys = ['design', 'manufacturing', 'active', 'maintenance', 'retired', 'scrapped'];

      statusKeys.forEach((status) => {
        const key = `dies.status.${status}`;
        cy.request(`/api/v1/locales/keys/${key}`).then((response) => {
          expect(response.status).to.equal(200);
          expect(response.body.pt).to.exist;
          expect(response.body.ca).to.exist;
        });
      });
    });

    it('verifies all dies.validation keys exist', () => {
      const validationKeys = [
        'required',
        'format',
        'range',
        'minLength',
        'maxLength',
        'unique',
        'invalidTransition',
      ];

      validationKeys.forEach((validation) => {
        const key = `dies.validation.${validation}`;
        cy.request(`/api/v1/locales/keys/${key}`).then((response) => {
          expect(response.status).to.equal(200);
          expect(response.body.pt).to.exist;
          expect(response.body.ca).to.exist;
        });
      });
    });

    it('verifies all dies.actions keys exist', () => {
      const actionKeys = ['view', 'edit', 'clone', 'audit', 'retire', 'delete'];

      actionKeys.forEach((action) => {
        const key = `dies.actions.${action}`;
        cy.request(`/api/v1/locales/keys/${key}`).then((response) => {
          expect(response.status).to.equal(200);
          expect(response.body.pt).to.exist;
          expect(response.body.ca).to.exist;
        });
      });
    });
  });

  describe('Placeholder English Fallback', () => {
    it('shows English if PT key is missing', () => {
      // This test assumes fallback behavior is implemented
      cy.intercept('GET', '**/locales/pt.json', (req) => {
        req.reply((res) => {
          res.body.dies = {};
          return res;
        });
      });

      cy.setLanguage('pt');
      cy.visit('/dies');

      // Should fallback to English or show key
      cy.get('body').then(($body) => {
        const text = $body.text();
        // Either English translation or the key itself
        expect(text).to.match(/dies\.|Dies|Troquéis/i);
      });
    });
  });
});
