# MAIL DI ESITO: mancano massime e minime dei giorni 4 e 5 (DAILYVARS).
# Invio tramite SMTP (default Office365, porta 587, STARTTLS).
# Credenziali e destinatari dalle variabili d'ambiente SALUTE_SMTP_USER, SALUTE_SMTP_PASSWORD,
# SALUTE_SMTP_SERVER, SALUTE_SMTP_PORT, SALUTE_MAIL_TO (impostate in italia_proc_23.sh).

import os
import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
smtp_user = os.environ['SALUTE_SMTP_USER']
smtp_password = os.environ['SALUTE_SMTP_PASSWORD']
server = os.environ.get('SALUTE_SMTP_SERVER', 'outlook.office365.com')
port = int(os.environ.get('SALUTE_SMTP_PORT', '587'))
# destinatari
recipients = [r.strip() for r in os.environ['SALUTE_MAIL_TO'].split(',') if r.strip()]
msg = MIMEMultipart("alternative")
msg["Subject"] = 'Procedura worklimate'
msg["From"] = smtp_user
msg["To"] = ", ".join(recipients)
msg.attach(MIMEText('\nNon sono stati trovati i file delle massime  e minime del 4 e 5 giorno!', 'plain'))
# connessione, autenticazione e invio
s = smtplib.SMTP(server, port)
s.ehlo()
s.starttls()
s.login(smtp_user, smtp_password)
s.sendmail(smtp_user, recipients, msg.as_string())
s.quit()
