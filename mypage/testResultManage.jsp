<%@ page contentType="text/html;charset=UTF-8" language="java" pageEncoding="UTF-8" %>
<%@ page import="java.util.*" %>
<%
    // 1. 의사 권한 확인 (HCP 권한이 없으면 쫓겨납니다)
    Map<String, String> user = (Map<String, String>) session.getAttribute("sks_current_user");
    if (user == null || !"HCP".equals(user.get("role"))) {
%>
    <script>
        alert("의사 권한이 필요한 페이지입니다.");
        location.href = "/login/login.jsp";
    </script>
<%
        return;
    }
%>
<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <title>SKS 병원 - 검사결과관리</title>
    <style>
        /* 진료예약 소스코드와 동일한 디자인 시스템 적용 */
        * { box-sizing: border-box; }
        body {
            font-family: 'Malgun Gothic', sans-serif;
            background-color: #f0f2f5;
            margin: 0;
            padding: 20px;
        }
        .container {
            max-width: 600px;
            margin: 30px auto;
            background: #fff;
            padding: 40px 30px;
            border-radius: 15px;
            box-shadow: 0 4px 8px rgba(0,0,0,0.1);
        }
        h1 { text-align: center; color: #333; margin-bottom: 20px; }
        label { display: block; margin-top: 15px; font-weight: bold; color: #555; }

        /* 모서리가 둥근 입력창 스타일 (보내주신 소스 기준) */
        input, select, textarea {
            width: 100%;
            padding: 12px;
            margin-top: 8px;
            border-radius: 8px;
            border: 1px solid #ccc;
            font-size: 15px;
        }

        input:focus, select:focus, textarea:focus {
            outline: none;
            border-color: #007bff;
        }

        .btn-group { display: flex; gap: 10px; margin-top: 30px; }
        button {
            flex: 1;
            padding: 14px;
            border: none;
            border-radius: 8px;
            cursor: pointer;
            font-weight: bold;
            font-size: 16px;
        }

        /* 버튼 색상 디자인 통일 */
        .btn-cancel { background-color: #e9ecef; color: #333; }
        .btn-submit { background-color: #007bff; color: white; }
        .btn-submit:hover { background-color: #0056b3; }

        hr { border: 0; border-top: 1px solid #eee; margin: 25px 0; }
        .info-text { font-size: 0.9em; color: #666; margin-top: -5px; }
    </style>
</head>
<body>
<div class="container">
    <h1>검사 결과 등록</h1>
    <p style="text-align: center; color: #666;">환자의 이름과 생년월일을 확인하여 결과를 입력하세요.</p>

    <form action="save_result_process.jsp" method="post">
        <label>환자 성함</label>
        <input type="text" name="patient_name" placeholder="실명을 입력하세요" required>

        <label>환자 생년월일</label>
        <input type="date" name="patient_birth" required>

        <hr> <label>검사 일자</label>
        <input type="date" name="test_date" required>

        <label>검사 종류</label>
        <select name="test_type" required>
            <option value="">검사 항목 선택</option>
            <option value="혈액검사">혈액검사</option>
            <option value="X-Ray">X-Ray</option>
            <option value="MRI">MRI</option>
            <option value="내시경">내시경</option>
            <option value="시력검사">시력검사</option>
        </select>

        <label>의사 소견 (판독 내용)</label>
        <textarea name="doctor_note" rows="5" placeholder="환자의 건강 상태 및 소견을 입력해주세요"></textarea>

        <div class="btn-group">
            <button type="button" class="btn-cancel" onclick="location.href='../mypage/mypage.jsp'">취소</button>
            <button type="submit" class="btn-submit">결과 등록 완료</button>
        </div>
    </form>
</div>
</body>
</html>
