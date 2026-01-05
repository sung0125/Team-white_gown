<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.util.*" %>

<%!
    public static String escHtml(String s) {
        if (s == null) return "";
        return s.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&#x27;");
    }
    public static String escAttr(String s) { return escHtml(s); }

    private static boolean isInternalMsg(String s) {
        if (s == null) return false;
        String t = s.trim();
        return t.contains("patient_id") || t.contains("patients") || t.contains("매핑");
    }
%>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    Object authCheck = session.getAttribute("sks_current_user");
    if (authCheck == null) {
%>
<script>
    alert("검사 결과 조회는 로그인 후 가능합니다.");
    location.href = "<%= escAttr(cp) %>/login/login.jsp";
</script>
<%
        return;
    }

    // ✅ 핵심: GET으로 들어오면(메인에서 다시 눌러 들어오는 경우 포함) 항상 초기화
    String method = request.getMethod();
    if ("GET".equalsIgnoreCase(method)) {
        session.removeAttribute("TR_AUTH");        // 인증 플래그
        session.removeAttribute("TR_PATIENT_ID");  // patient_id
        session.removeAttribute("TR_NAME");        // 이름 표시용(있다면)
        session.removeAttribute("TR_LAST_LIST");   // 목록 캐시(있다면)
        session.removeAttribute("TR_LAST_DETAIL"); // 상세 캐시(있다면)
    }

    // back에서 forward로 넘긴 값들(있으면 사용)
    @SuppressWarnings("unchecked")
    List<Map<String, String>> searchResults = (List<Map<String, String>>) request.getAttribute("searchResults");
    @SuppressWarnings("unchecked")
    Map<String, String> detail = (Map<String, String>) request.getAttribute("detail");

    String mode = request.getParameter("mode");
    String message = (String) request.getAttribute("message");

    // 내부 메시지 화면 노출 금지
    if (isInternalMsg(message)) {
        message = null;
    }

    boolean hasResults = (searchResults != null && !searchResults.isEmpty());
    boolean isDetail = ("detail".equals(mode));
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>검사결과조회 - SKS 병원</title>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');

        :root {
            --primary-color: #2563eb;
            --dark-blue: #1e40af;
            --success-color: #10b981;
            --danger-color: #ef4444;
            --gray-100: #f3f4f6;
            --gray-200: #e5e7eb;
            --gray-500: #6b7280;
            --gray-800: #1f2937;
        }

        body {
            font-family: 'Pretendard', sans-serif;
            background: #f8fafc;
            margin: 0;
            padding: 0;
            color: var(--gray-800);
            line-height: 1.5;
        }

        .container {
            max-width: 800px;
            margin: 60px auto;
            background: #fff;
            padding: 50px;
            border-radius: 24px;
            box-shadow: 0 20px 25px -5px rgba(0, 0, 0, 0.1), 0 10px 10px -5px rgba(0, 0, 0, 0.04);
            position: relative;
        }

        h1 { font-size: 28px; margin-bottom: 35px; color: var(--gray-800); letter-spacing: -0.025em; font-weight: 800; text-align: center; }
        .detail-title { font-size: 24px; margin-top: 0; border-bottom: 2px solid var(--gray-100); padding-bottom: 20px; color: var(--primary-color); font-weight: 800; }

        .btn-home {
            padding: 10px 18px;
            border: 1px solid var(--gray-200);
            border-radius: 10px;
            background: #fff;
            color: var(--gray-500);
            font-size: 14px;
            text-decoration: none;
            font-weight: 500;
            transition: all 0.2s;
        }
        .btn-home:hover {
            background: var(--gray-100);
            color: var(--gray-800);
            border-color: var(--gray-500);
        }

        .pos-top-right { position: absolute; top: 50px; right: 50px; }
        .btn-full { width: 100%; margin-top: 15px; display: flex; align-items: center; justify-content: center; box-sizing: border-box; }

        .form-group { margin-bottom: 25px; }
        label { font-weight: 600; font-size: 14px; color: var(--gray-500); display: block; margin-bottom: 8px; margin-left: 4px; }
        input {
            width: 100%; padding: 16px; border: 1px solid var(--gray-200); border-radius: 12px;
            box-sizing: border-box; font-size: 16px; background-color: #fafafa;
            transition: all 0.2s;
        }
        input:focus { outline: none; border-color: var(--primary-color); background-color: #fff; box-shadow: 0 0 0 4px rgba(37, 99, 235, 0.1); }

        .btn-submit {
            width: 100%; padding: 18px; border: none; border-radius: 12px;
            background: var(--primary-color); color: #fff; font-size: 18px; font-weight: 700;
            cursor: pointer; transition: all 0.2s; margin-top: 10px;
        }
        .btn-submit:hover { background: var(--dark-blue); transform: translateY(-1px); }

        .result-card {
            width: 100%; text-align: left; background: #fff; border: 1px solid var(--gray-200); padding: 28px; margin-bottom: 16px;
            border-radius: 16px; cursor: pointer; display: flex; justify-content: space-between; align-items: center;
            transition: all 0.2s; text-decoration: none;
        }
        .result-card:hover { border-color: var(--primary-color); transform: translateY(-2px); box-shadow: 0 10px 15px -3px rgba(0,0,0,0.05); }
        .test-name { font-size: 20px; font-weight: 700; color: var(--primary-color); display: block; margin-bottom: 6px; }
        .test-date { font-size: 14px; color: var(--gray-500); }

        .badge { padding: 8px 16px; border-radius: 8px; font-size: 13px; font-weight: 700; text-align: center; min-width: 100px; }
        .status-available { background: #ecfdf5; color: var(--success-color); }
        .status-pending { background: var(--gray-100); color: var(--gray-500); }

        .back-link { text-decoration: none; color: var(--gray-500); font-size: 15px; margin-bottom: 30px; display: inline-block; font-weight: 600; transition: 0.2s; }
        .back-link:hover { color: var(--primary-color); }

        .login-info-box {
            background-color: #eef7ff;
            padding: 15px;
            border-radius: 10px;
            text-align: center;
            margin-bottom: 15px;
            border: 1px dashed var(--primary-color);
        }

        .msg-warn {
            background:#fffbeb; color:#b45309; padding:16px; border-radius:12px; margin-bottom:22px;
            border:1px solid #fde68a; text-align:center; font-size:14px; font-weight:700;
        }

        @media (max-width: 640px) {
            .container { margin: 20px; padding: 30px; }
            .pos-top-right { position: relative; top: 0; right: 0; margin-bottom: 20px; width: 100%; box-sizing: border-box; }
        }
    </style>
</head>
<body>
<div class="container">

<%-- ✅ 1) 기본 진입은 항상 “비밀번호 입력” 화면 (조회 버튼은 back으로 보냄) --%>
<% if (!hasResults && !isDetail) { %>

    <h1>검사 결과 조회</h1>

    <% if (message != null && !message.trim().isEmpty()) { %>
        <div class="msg-warn"><%= escHtml(message) %></div>
    <% } %>

    <form action="<%= escAttr(cp) %>/test-results/test-results_back.jsp" method="post">
        <div class="login-info-box">
            <strong>본인 확인</strong>
            <br><small>본인 확인을 위해 <b>로그인 비밀번호</b>를 입력해주세요.</small>
        </div>

        <%-- 너희 back이 patient_id를 필요로 한다면 여기 방식으로 유지해야 함.
             (원래 patient_id를 입력 안 받았다면 back에서 session user -> patients 매핑으로 patient_id를 찾는 구조여야 함)
             지금은 back이 patient_id 기반이므로, patient_id가 세션에서 정해지게 바꿔야 함(추가로 원하면 back도 맞춰줄게).
        --%>

        <div class="form-group">
            <label>로그인 비밀번호</label>
            <input type="password" name="password" required placeholder="비밀번호를 입력해 주세요">
        </div>

        <button type="submit" class="btn-submit">본인 인증 및 결과 조회</button>
        <a href="<%= escAttr(cp) %>/index.jsp" class="btn-home btn-full">메인으로 돌아가기</a>
    </form>

<%-- ✅ 2) 목록 화면 --%>
<% } else if (!isDetail) { %>

    <a href="<%= escAttr(cp) %>/index.jsp" class="btn-home pos-top-right">메인으로 돌아가기</a>
    <h1 style="text-align:left;"><%= "검사 목록" %></h1>

    <% if (!hasResults) { %>
        <div style="text-align:center; padding:60px; color:var(--gray-500); font-size:16px; font-weight:700;">조회된 검사 내역이 없습니다.</div>
        <div style="text-align:center;"><a href="<%= escAttr(cp) %>/test-results/test-results.jsp" class="btn-home">다시 확인하기</a></div>
    <% } else { %>
        <p style="color:var(--gray-500); font-size:15px; margin-bottom:35px; font-weight:700;">상세 리포트를 확인하시려면 검사 항목을 선택하세요.</p>

        <% for (Map<String, String> r : searchResults) { %>
            <form method="post" action="<%= escAttr(cp) %>/test-results/test-results_back.jsp" style="margin:0;">
                <input type="hidden" name="mode" value="detail">
                <input type="hidden" name="patient_id" value="<%= escAttr(r.get("patient_id")) %>">
                <input type="hidden" name="result_id" value="<%= escAttr(r.get("result_id")) %>">

                <button type="submit" class="result-card">
                    <div>
                        <span class="test-name"><%= escHtml(r.get("test_type")) %></span>
                        <span class="test-date">검사일: <%= escHtml(r.get("test_date")) %></span>
                    </div>
                    <span class="badge <%= "판독중".equals(r.get("status")) ? "status-pending" : "status-available" %>">
                        <%= escHtml(r.get("status")) %>
                    </span>
                </button>
            </form>
        <% } %>
    <% } %>

<%-- ✅ 3) 상세 화면 --%>
<% } else { %>

    <a href="<%= escAttr(cp) %>/test-results/test-results.jsp" class="back-link">← 목록으로 돌아가기</a>
    <a href="<%= escAttr(cp) %>/index.jsp" class="btn-home pos-top-right">메인으로 돌아가기</a>

    <% if (detail == null) { %>
        <div style="text-align:center; padding:60px; color:var(--gray-500); font-size:16px; font-weight:700;">조회된 검사 내역이 없습니다.</div>
    <% } else { %>
        <h2 class="detail-title"><%= escHtml(detail.get("test_type")) %> 상세 결과</h2>
        <div style="margin-top:18px;color:var(--gray-500);font-weight:700;">
            검사일: <%= escHtml(detail.get("test_date")) %> / 상태: <%= escHtml(detail.get("status")) %>
        </div>
        <div style="margin-top:22px;padding:18px;border:1px solid var(--gray-200);border-radius:14px;background:#f8fafc;">
            <div style="font-weight:900;margin-bottom:8px;">의사 소견</div>
            <div><%= escHtml(detail.get("doctor_note")) %></div>
        </div>
    <% } %>

<% } %>

</div>
</body>
</html>

