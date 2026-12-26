-- Oracle equivalent of SQL Server's database-level ddlDatabaseTriggerLog.
-- Run last as SYS, after all sample objects have been created.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET DEFINE OFF;

CREATE OR REPLACE TRIGGER SYS.DDL_DATABASE_TRIGGER_LOG
AFTER DDL ON DATABASE
DECLARE
  l_sql_parts ORA_NAME_LIST_T;
  l_part_count PLS_INTEGER;
  l_sql_text CLOB;
  l_event_xml XMLTYPE;
BEGIN
  IF ORA_DICT_OBJ_OWNER IS NULL
     OR ORA_DICT_OBJ_OWNER NOT IN (
       'DBO', 'HUMANRESOURCES', 'PERSON', 'PRODUCTION', 'PURCHASING', 'SALES'
     )
  THEN
    RETURN;
  END IF;

  l_part_count := ORA_SQL_TXT(l_sql_parts);
  l_sql_text := TO_CLOB('');
  IF l_part_count > 0 THEN
    FOR i IN 1 .. l_part_count LOOP
      l_sql_text := l_sql_text || l_sql_parts(i);
    END LOOP;
  END IF;
  IF l_sql_text IS NULL THEN
    l_sql_text := TO_CLOB(ORA_SYSEVENT);
  END IF;

  SELECT XMLELEMENT(
           "EVENT_INSTANCE",
           XMLFOREST(
             ORA_SYSEVENT AS "EventType",
             ORA_DICT_OBJ_TYPE AS "ObjectType",
             ORA_DICT_OBJ_OWNER AS "SchemaName",
             ORA_DICT_OBJ_NAME AS "ObjectName",
             ORA_LOGIN_USER AS "LoginUser",
             REGEXP_REPLACE(l_sql_text, '[[:cntrl:]]', ' ') AS "SQLText"
           )
         )
  INTO l_event_xml
  FROM dual;

  INSERT INTO DBO.DATABASELOG
    (POSTTIME, DATABASEUSER, EVENT, "SCHEMA", "OBJECT", TSQL, XMLEVENT)
  VALUES
    (SYSTIMESTAMP, ORA_LOGIN_USER, ORA_SYSEVENT, ORA_DICT_OBJ_OWNER,
     ORA_DICT_OBJ_NAME, TO_NCLOB(l_sql_text), l_event_xml);
END;
/
